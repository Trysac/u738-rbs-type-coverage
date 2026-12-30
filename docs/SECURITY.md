# Security

The library reads Ruby and RBS files that may come from someone else.

## Defended

- Files are parsed and never run, loaded or evaluated.
- The library uses no network, credentials or external programs. It writes one file, and only when the Rake task gets `OUTPUT`.
- A baseline is plain JSON, and its content is checked before it is used.

## Not defended

- The depth of nested code and the size of the files have no limit. A file made for it can use much memory or overflow the stack. Limit the process when you measure code you do not trust.
- Links inside the root are read as the system resolves them, so they may lead outside it. File names and parser messages are printed as they are.
- It does not check that the signatures are correct.

Report a vulnerability as [SECURITY.md](../SECURITY.md) says.
