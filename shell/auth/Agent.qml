import Quickshell.Services.Polkit

// The polkit agent itself, in a file of its own: auth/Auth.qml loads it by path, so a Quickshell built
// without the Polkit module only loses this, not the shell.
PolkitAgent {}
