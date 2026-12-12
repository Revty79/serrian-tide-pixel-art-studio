# Anatomy and pose reader licenses

## Adult character assets

The adult mesh, rigs, skin weights, and selected morph data come from MakeHuman v1.3.0 at commit `1f508f6083b2f823dab15de924b3bde72e08d77c`. The asset terms are CC0 1.0 Universal and permit modification and commercial redistribution. Attribution is optional. The original notices identify the MakeHuman Team, Data Collection AB, Joel Palmius, and Jonas Hauquier. The MakeHuman application code is AGPL-3.0-or-later. This studio includes an independent asset compiler and GDScript implementation. The compiler reads MakeHuman data files and ships the selected data in a different representation. [Pinned MakeHuman license](https://github.com/makehumancommunity/makehuman/blob/1f508f6083b2f823dab15de924b3bde72e08d77c/LICENSE.md) · [CC0 legal code](https://creativecommons.org/publicdomain/zero/1.0/legalcode)

The mesh data come from `makehuman/data/3dobjs/base.obj`. The skeleton and weights come from `makehuman/data/rigs/default.mhskel` and `default_weights.mhw`. The compiler records every chosen adult body target and all additional adjustment paths under `makehuman/data/targets`. [Asset compiler](../tools/build_anatomy_asset.py)

The official CC0 system archive supplies the following meshes, fitting data, and diffuse textures. The compiler pins SHA-256 `B542127A8E25547C7C29C19F2D1D2ADB9A664C80396ECD694095DBC8028A0107` and checks the selected mesh descriptors for the CC0 notice. The original outfit art includes the MakeHuman mark. CC0 covers the artwork copyright and leaves trademark rights with their holders. [System archive and individual asset terms](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html)

| Studio item | Publisher asset |
| --- | --- |
| Training clothes | `clothes/female_sportsuit01` |
| Casual clothes | `clothes/male_casualsuit02` |
| Shoes | `clothes/shoes02` |
| Hat | `clothes/fedora01` |
| Crop, bob and curls | `hair/short03`, `hair/bob02`, `hair/afro01` |
| Brows | `eyebrows/eyebrow001` |
| Eyes | `eyes/high-poly` with `eyes/materials/brown_eye.png` |

The practice courier and original hand and wrist props were authored for this studio. The practice courier may be used, modified, and redistributed commercially under CC0 1.0.

## Optional Windows pose reader

The optional folder alongside the program contains the Google MediaPipe 0.10.32 Windows x64 package and its CPU Pose Landmarker Lite model. Both are identifiable by pinned hashes. The runtime and Google's model are under Apache License 2.0. The publisher's model card describes the landmark output and task. The Python script calls the CPU image task and writes only landmark coordinates, presence and visibility estimates. [MediaPipe software license](https://github.com/google-ai-edge/mediapipe/blob/v0.10.32/LICENSE) · [Pose Landmarker documentation](https://ai.google.dev/edge/mediapipe/solutions/vision/pose_landmarker) · [Lite model card](https://huggingface.co/litert-community/MediaPipe-PoseLandmarker-Lite)

The folder includes Python 3.12.10 Windows x64 embed under the Python Software Foundation license and the dependency wheels installed from the pinned lock. Upstream license and notice files are kept alongside the wheels' installed metadata, including notices for bundled native components. Apache distributions retain the license and any package notices. The software collection includes BSD, MIT, Apache, PSF, HPND, MPL-2.0, and additional notices for incorporated components. Review the included files for each dependency's exact terms. [Python redistribution terms](https://docs.python.org/3.12/license.html) · [Pinned wheel inventory](../tools/pose_runtime.lock)

The licensed acceptance reference is [Woman yoga pose.jpg](https://commons.wikimedia.org/wiki/File:Woman_yoga_pose.jpg) by BodyBendYoga/Nappy.co, marked CC0 on Wikimedia Commons. It is a developer reference and stays outside the application package. The test scripts also generate original synthetic drawings.
