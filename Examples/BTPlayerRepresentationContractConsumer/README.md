# Contract-only map consumer

`BTMapAuthorPlayerName.uc` is a compile-ready consumer example. Its `make.ini` imports `BTPlayerRepresentationContract` and does not import `BTPlayerRepresentationVX` or any Trials package. The class demonstrates both measurement-first and direct rendering calls.

To validate the binary boundary with the native compiler, first run `BTPlayerRepresentationContract\Make.bat`, then run this folder's `Make.bat`. The resulting consumer package should remain loadable if the optional provider package is absent.
