# worse_query-ios

a sandbox escape proof-of-concept (PoC) for ios 26 and 27, specifically adapted to work within livecontainer and sidestore.

## what is this?

this project is a modified and improved implementation of the original `worse_query` exploit. the primary goal of this specific repository is to provide a swift wrapper and obj-c bridge that successfully resolves the app group identifier when running inside a containerized environment like livecontainer, or when sideloaded via sidestore.

if you have experienced the `-1 (failed to access group)` or `-5 (query rejected)` errors inside livecontainer, this adaptation fixes that by dynamically fetching the real app group entitlement and stripping the full path returned by the system.

## requirements and limitations

- **supported ios versions:** ios 26.0 to 26.7.2, and ios 27.0 to 27.3 beta 1.
- **unsupported:** apple patched this vulnerability in ios 27.3 beta 2 and newer. this exploit will not work on those versions.
- the target application must have a valid app group entitlement (this is handled automatically when installing through sidestore or running in livecontainer).

## how to use

1. clone the repository.
2. build the project using the provided github actions workflow (or build locally via xcode).
3. the workflow will output an unsigned/signed ipa.
4. install the ipa via sidestore, altstore, or run it inside livecontainer.
5. open the app, enter a target path (e.g., `/private/var/mobile/Containers/Shared/AppGroup/`), and press `consume sandbox extension`.
6. if successful, you will receive a valid handle (a positive number) and the app can read/write to the target path until the extension is released.

## credits

- **taj c (forcequit)** - author of the original `worse_query` exploit.
- **lunginspector & skadz** - for the `erosion` project and the `getappgroup()` swift implementation reference.
