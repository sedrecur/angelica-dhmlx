# gtnh-shaders
Personal Angelica/Iris shaderpack for GTNH 2.9 on an M1 Pro. GLSL 1.20, so it runs
on Angelica's OpenGL (Apple GL 4.1 core) and SDL GPU (Metal) backends.

Install into an instance as a real folder whose `shaders` subfolder links here.
Angelica won't list a pack that is itself a symlink: its pack discovery walks the
folder with `Files.walk`, which doesn't follow a symlink at the starting path.

    mkdir -p <instance>/.minecraft/shaderpacks/gortato-dev
    ln -s ~/projects/mc/gtnh-shaders/shaders <instance>/.minecraft/shaderpacks/gortato-dev/shaders

Edit here, press R in game to reload.
