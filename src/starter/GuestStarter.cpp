// Copyright 2026, Angelo Scarnà. All rights reserved.
// Distributed under the terms of the MIT License.

// An input_server filter that starts the guest support at login: input_server
// loads it in every session, so no file of the users has to change. It lets
// every event through.

#include <InputServerFilter.h>

#include <new>

#include <sys/wait.h>
#include <unistd.h>


// System accounts, among them the one of the login screen.
static const uid_t kFirstUserUid = 1000;

static const char* const kStarter = "/system/boot/StartVMwareWhenReady";


class VMwareGuestStarter : public BInputServerFilter {
public:
	virtual status_t InitCheck();
};


status_t
VMwareGuestStarter::InitCheck()
{
	if (getuid() < kFirstUserUid)
		return B_OK;

	// Twice, so that the script is nobody's child here and leaves no zombie.
	pid_t child = fork();
	if (child == 0) {
		if (fork() == 0) {
			// Not input_server's open devices: the agents stay running.
			closefrom(3);
			setsid();
			execl("/bin/sh", "sh", kStarter, (char*)NULL);
		}
		_exit(0);
	}
	if (child > 0)
		waitpid(child, NULL, 0);
	return B_OK;
}


extern "C" _EXPORT BInputServerFilter*
instantiate_input_filter()
{
	return new(std::nothrow) VMwareGuestStarter();
}
