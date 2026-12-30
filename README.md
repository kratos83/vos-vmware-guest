# VMware guest integration for V\OS

Text clipboard, files dragged from the host, time synchronization, shared
folders and a preflet with a Deskbar icon, on top of open-vm-tools.

Packaged in vitruvianports as `vos-vmware-guest`. An `input_server`
add-on starts it at login, so no file of the users is changed.

`third_party/open-vm-tools` holds the parts of
[open-vm-tools](https://github.com/vmware/open-vm-tools) that the drag and drop
plugin is built from, at commit `ec3aeb7d90dcbb04604110f1c7a0ee60c7061cb0`,
unchanged, under the LGPL 2.1 (`third_party/open-vm-tools/COPYING`). The rest is
under the MIT license (`LICENSE`).

```
make && make check
```
