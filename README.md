# Arrow Vale

Original native 3D archery game in Swift, SwiftUI and SceneKit. No original SplitApple code, audio, models, textures, images, levels or other assets are used. Everything displayed is generated procedurally by code.

## Play

Landscape orientation, iOS 16 or newer. Touch and hold the scenery to draw your bow, drag to aim and release to shoot. The gold trajectory markers show the predicted path for the current charge. Wind varies after each shot. Use fixed or moving targets, practice mode or a 10-arrow challenge.

## Build

Requires macOS, Xcode and its iPhoneOS SDK. From the repository root:

```sh
bash Scripts/build.sh
```

The script compiles and runs the physics tests, builds the native ARM64 Mach-O, creates the original icons and app metadata, signs ad hoc, checks the architecture and generates `build/ArrowVale.ipa`. An iOS signing/provisioning tool is required to install the resulting IPA on a regular iPhone. No emulation or web wrapper.

The included GitHub Actions workflow can build the project on an available macOS runner. The application itself must still be tested on a physical iPhone; build checks do not guarantee hardware runtime behavior.
