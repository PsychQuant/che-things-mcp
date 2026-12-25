## 1. Tests

- [x] 1.1 "A released binary holds no path of the build machine" and "A binary with such a path is not signed": the Examples in `Tests/CheThingsMCPTests/BuildPathsTests.swift`, with small programs that are built on the spot

## 2. Implementation

- [x] 2.1 "A released binary holds no path of the build machine": `scripts/build-paths.sh`, called in `scripts/build-mcpb.sh`
- [x] 2.2 "A binary with such a path is not signed": the check in `scripts/build-mcpb.sh` and `scripts/sign-and-notarize.sh`
- [x] 2.3 `README.md` and `CHANGELOG.md`
