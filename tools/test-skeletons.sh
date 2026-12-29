#!/bin/zsh
# Runs beside an open Nimbus: the test host gets its own home and build, so the real library and session stay untouched.
set -u
cd "${0:A:h}/.."
work="$PWD/build/skeleton-tests"
mkdir -p "$work/home/Library"
packages=(~/Library/Developer/Xcode/DerivedData/Nimbus-*/SourcePackages(N))
reuse=()
(( $#packages )) && reuse=(-clonedSourcePackagesDirPath "$packages[1]" -disableAutomaticPackageResolution)

TEST_RUNNER_CFFIXED_USER_HOME="$work/home" xcodebuild test -project Nimbus.xcodeproj -scheme Nimbus \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath "$work/dd" $reuse \
    -parallel-testing-enabled NO -only-testing:NimbusTests/SkeletonSizeTests CODE_SIGNING_ALLOWED=NO \
    > "$work/log.txt" 2>&1
code=$?
# Otherwise macOS may hand a `nimbus://` link to this copy, which has no session.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
    -u "$work/dd/Build/Products/Debug/Nimbus.app" 2>/dev/null
grep -E '\.swift:.*error: |↳ .*(live [0-9]|laid out)|✔ Test run|✘ Test run|\*\* TEST' "$work/log.txt"
(( code )) && echo "Full log: $work/log.txt"
exit $code
