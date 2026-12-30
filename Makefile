# VMware guest integration for V\OS. Needs vos-dev, vos-buildtools,
# open-vm-tools, libglib2.0-dev, libsigc++-2.0-dev and libtirpc-dev.

VOS_CFLAGS = $(shell pkg-config --cflags vos)
CXXFLAGS ?= -O2 -g
CFLAGS ?= -O2 -g
FLAGS = $(CPPFLAGS) $(CXXFLAGS) -std=c++17 -Wall -Wno-multichar -fPIC
LDLIBS_BE = -lbe -lroot
# Set by the package build, so that Deskbar can load the preflet.
RUNNABLE_LDFLAGS ?=
# AboutWindow.h is private, and not every vos.pc lists its directory.
PRIVATE = -I/system/develop/headers/private/interface

B = build
PLUGIN = $(B)/libdndcpVos.so
PROGRAMS = $(B)/vmware_clipboard $(B)/VMware $(B)/VMwareStatus
ADDON = $(B)/vmware_guest_starter
TESTS = $(B)/vmware_clipboard_test $(B)/vmware_dnd_staged_files_test \
	$(B)/vmware_guest_settings_test
INCLUDES = -Isrc/preferences -Isrc/vmware_clipboard

# Attaches the resources of the program being built.
RESOURCES = rc -o $@.rsrc $(filter %.rdef,$^) && xres -o $@ $@.rsrc

all: $(PROGRAMS) $(PLUGIN) $(ADDON)

$(B) $(B)/obj:
	mkdir -p $@

$(B)/vmware_clipboard: src/vmware_clipboard/VMwareClipboardAgent.cpp \
		src/vmware_clipboard/vmware_clipboard.rdef | $(B)
	$(CXX) $(FLAGS) $(VOS_CFLAGS) $(INCLUDES) -o $@ $(filter %.cpp,$^) \
		$(LDFLAGS) $(LDLIBS_BE)
	$(RESOURCES)

$(B)/VMware: src/preferences/VMware.cpp src/preferences/VMwareTray.cpp \
		src/preferences/VMware.rdef | $(B)
	$(CXX) $(FLAGS) $(VOS_CFLAGS) $(PRIVATE) $(INCLUDES) -o $@ \
		$(filter %.cpp,$^) $(LDFLAGS) $(if $(RUNNABLE_LDFLAGS),-shared $(RUNNABLE_LDFLAGS)) \
		-llocalestub -ltracker $(LDLIBS_BE)
	$(RESOURCES)

$(B)/VMwareStatus: src/preferences/VMwareStatus.cpp \
		src/preferences/VMwareStatus.rdef | $(B)
	$(CXX) $(FLAGS) $(VOS_CFLAGS) $(PRIVATE) $(INCLUDES) -o $@ \
		$(filter %.cpp,$^) $(LDFLAGS) $(LDLIBS_BE)
	$(RESOURCES)

# The vmtoolsd plugin for drag and drop from the host. The protocol code is the
# one of open-vm-tools (LGPL 2.1), in third_party.
OVT = third_party/open-vm-tools
DNDCP = $(OVT)/services/plugins/dndcp
PLUGIN_SOURCES = src/vmware_dnd/VosDnDPlugin.cpp \
	$(addprefix $(DNDCP)/, \
		dnd/dndClipboard.c dnd/dndCommon.c dnd/dndCPMsgV4.c \
		dnd/dndLinux.c dnd/dndMsg.c \
		dndGuestBase/dndFileList.cc dndGuestBase/dndRpcV3.cc \
		dndGuestBase/guestDnDCPMgr.cc dndGuestBase/guestDnDDest.cc \
		dndGuestBase/guestDnDSrc.cc dndGuestBase/guestDnDMgr.cc \
		dndGuestBase/guestFileTransfer.cc \
		dndGuest/copyPasteRpcV3.cc dndGuest/copyPasteRpcV4.cc \
		dndGuest/guestCopyPasteDest.cc dndGuest/guestCopyPasteMgr.cc \
		dndGuest/guestCopyPasteSrc.cc dndGuest/dndRpcV4.cc \
		dndGuest/fileTransferRpcV4.cc dndGuest/rpcV3Util.cpp \
		dndGuest/rpcV4Util.cpp dndGuest/dndCPTransportGuestRpc.cpp \
		dndGuest/vmGuestDnDCPMgr.cc dndGuest/vmGuestDnDMgr.cc \
		dndGuest/vmGuestDnDSrc.cc dndGuest/vmGuestFileTransfer.cc)

PLUGIN_FLAGS = -fPIC -w -DDND_VM -DVMX86_TOOLS -DUSING_AUTOCONF=1 \
	-DVMTOOLS_USE_GLIB -Isrc/vmware_dnd -I$(OVT)/lib/include \
	-I$(DNDCP)/dnd -I$(DNDCP)/dndGuest -I$(DNDCP)/dndGuestBase \
	-I$(DNDCP)/stringxx -I$(DNDCP) \
	$(shell pkg-config --cflags glib-2.0 sigc++-2.0 libtirpc)

PLUGIN_OBJECTS = $(addprefix $(B)/obj/, \
	$(addsuffix .o, $(notdir $(PLUGIN_SOURCES))))
vpath %.c $(sort $(dir $(PLUGIN_SOURCES)))
vpath %.cc $(sort $(dir $(PLUGIN_SOURCES)))
vpath %.cpp $(sort $(dir $(PLUGIN_SOURCES)))

$(B)/obj/%.c.o: %.c | $(B)/obj
	$(CC) $(CPPFLAGS) $(CFLAGS) $(PLUGIN_FLAGS) -c -o $@ $<

$(B)/obj/%.cc.o: %.cc | $(B)/obj
	$(CXX) $(CPPFLAGS) $(CXXFLAGS) -std=c++17 -fpermissive $(PLUGIN_FLAGS) \
		-c -o $@ $<

$(B)/obj/%.cpp.o: %.cpp | $(B)/obj
	$(CXX) $(CPPFLAGS) $(CXXFLAGS) -std=c++17 -fpermissive $(PLUGIN_FLAGS) \
		-c -o $@ $<

# The open-vm-tools packages ship only the versioned library names.
# A missing symbol would otherwise only show when vmtoolsd loads the plugin.
$(PLUGIN): $(PLUGIN_OBJECTS)
	$(CXX) -shared -o $@ $^ $(LDFLAGS) -Wl,--no-undefined \
		-l:libvmtools.so.0 -l:libhgfs.so.0 \
		$(shell pkg-config --libs glib-2.0 sigc++-2.0 libtirpc)

# Loaded by input_server, which provides the BInputServerFilter symbols.
$(ADDON): src/starter/GuestStarter.cpp | $(B)
	$(CXX) $(FLAGS) $(VOS_CFLAGS) -shared -o $@ $< $(LDFLAGS) $(LDLIBS_BE)

# Host tests.
$(B)/%_test: tests/%_test.cpp | $(B)
	$(CXX) -std=c++17 -Wall $(INCLUDES) -Isrc/vmware_dnd -o $@ $<

check: $(TESTS)
	for t in $(TESTS); do $$t || exit 1; done

install: all
	install -d $(DESTDIR)/system/servers $(DESTDIR)/system/add-ons/VMware
	install -m 0755 $(B)/vmware_clipboard $(DESTDIR)/system/servers/
	install -m 0755 $(B)/VMware $(B)/VMwareStatus \
		$(DESTDIR)/system/add-ons/VMware/
	install -D -m 0644 $(PLUGIN) \
		$(DESTDIR)/usr/lib/x86_64-linux-gnu/open-vm-tools/plugins/vmusr/libdndcpVos.so
	install -D -m 0755 data/vos-vmware-menu $(DESTDIR)/usr/libexec/vos-vmware-menu
	install -D -m 0755 data/StartGuestAgents \
		$(DESTDIR)/system/boot/StartGuestAgents
	install -D -m 0755 data/session-vmware \
		$(DESTDIR)/system/boot/session.d/vmware
	install -D -m 0755 data/StartVMwareWhenReady \
		$(DESTDIR)/system/boot/StartVMwareWhenReady
	install -D -m 0755 $(ADDON) \
		$(DESTDIR)/system/add-ons/input_server/filters/vmware_guest_starter
	install -D -m 0644 data/vos-vmware-menu.service \
		$(DESTDIR)/usr/lib/systemd/system/vos-vmware-menu.service

clean:
	rm -f $(PROGRAMS) $(PLUGIN) $(ADDON) $(TESTS) $(PROGRAMS:=.rsrc) $(PLUGIN_OBJECTS)

.PHONY: all check install clean
