# CaramelCat

A Chinese-language menu bar companion for Apple silicon Macs running macOS 14+. [Download the app and optional Codex skill](https://github.com/QiushanHuang/CaramelCat/releases/latest). Verify the archive against SHA256SUMS.txt. This is an ad-hoc signed build without Apple notarization. If macOS blocks it, review [Apple’s guidance](https://support.apple.com/en-us/102445) or build locally.

Unzip CaramelCat-macOS-arm64.zip and drag CaramelCat.app to Applications. Click to wave, double-click to jump, Option-click to throw yarn. Drag the cat to move it. Right-click it or use the cat icon in the menu bar to reach settings.

## Bring your own cat

Unzip caramel-cat.zip to ~/.codex/skills/caramel-cat so SKILL.md is directly inside that directory. Start a new Codex chat. You need Python 3.10+, Node 18+, ImageMagick 7 and access to ImageGen. Swift tools are required for local Vision cutouts or independent app builds. Image generation can take many calls and sends the selected images to the image service.

> Use $caramel-cat with my cat photos in [folder]. Confirm the face, age and markings first. Make the full caramel pixel animation set. Export MyCat.caramelcat for my downloaded app and keep a private replay cache.

In the menu bar, select 导入猫咪… and pick MyCat.caramelcat. Switch cats via 我的猫咪. The app copies the pack into Application Support. Keep source photos and replay data private.

For a standalone app, ask the skill to create a custom icon and compile the Swift template as a separately named app. For the bundled example, clone the repository and run `python3 -B tools/build.py` followed by `python3 -B tools/check.py`. Launch `dist/CaramelCat.app`. The example build needs no AI service.
