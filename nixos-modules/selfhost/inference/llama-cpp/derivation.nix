{ stdenv, fetchzip, fetchurl, cmake, ninja, python3, vulkan-headers, vulkan-loader }:

let
    version = "1.2.0";

    # Raw archive hashes from ggml/src/ggml-vulkan/cmake/shaderc/sources.json.
    shaderc = fetchurl {
        url = "https://codeload.github.com/google/shaderc/tar.gz/b64fd42c4a2a9d501c47aca5d3571f7673a5e9cc";
        sha256 = "b0f73c2f50df5f24e78fae6d04f1e95131c65ea3ea13fd8998a317a5d632a51f";
    };
    glslang = fetchurl {
        url = "https://codeload.github.com/KhronosGroup/glslang/tar.gz/e1b562a8bed273a02f30b59b66a5d499793cede5";
        sha256 = "907174a24713c6202c146f164bf81783f1fbc79c8cb821a30f18f159eb980312";
    };
    spirv-tools = fetchurl {
        url = "https://codeload.github.com/KhronosGroup/SPIRV-Tools/tar.gz/ef96ed763b43b59b33b31b362f09a02b729fa1c9";
        sha256 = "82c62146083fd558735a3171cf97cfc47903ca7d368482e87f94bd44883c0f00";
    };
    spirv-headers = fetchurl {
        url = "https://codeload.github.com/KhronosGroup/SPIRV-Headers/tar.gz/04fd3caa1e8267e4d95c806cad901181728e1006";
        sha256 = "392f4801409aad9c4f1b77745f179952fd6264e4c8bd0fc1bc45dfa6807bf6d0";
    };
in stdenv.mkDerivation {
    pname = "llama-cpp-glimmer";
    inherit version;
    src = fetchzip {
        name = "v${version}";
        url = "https://codeload.github.com/ggml-org/llama.cpp/tar.gz/refs/tags/v${version}";
        extension = "tar.gz";
        hash = "sha256-lXTHl74vx6vzPJnHvajH0CCKd9y0rUM7KJZzZm7UmmM=";
    };

    nativeBuildInputs = [ cmake ninja python3 ];
    buildInputs = [ vulkan-headers vulkan-loader ];
    strictDeps = true;

    postPatch = ''
        mkdir -p shaderc-local
        tar -xzf ${shaderc} --strip-components=1 -C shaderc-local
        mkdir -p shaderc-local/third_party/{glslang,spirv-tools,spirv-headers}
        tar -xzf ${glslang} --strip-components=1 -C shaderc-local/third_party/glslang
        tar -xzf ${spirv-tools} --strip-components=1 -C shaderc-local/third_party/spirv-tools
        tar -xzf ${spirv-headers} --strip-components=1 -C shaderc-local/third_party/spirv-headers
    '';

    preConfigure = ''
        cmakeFlagsArray+=("-DGGML_VULKAN_SHADERC_SOURCE_DIR=$PWD/shaderc-local")
    '';
    cmakeFlags = [
        "-DGGML_VULKAN=ON"
        "-DGGML_NATIVE=OFF"
        "-DGGML_VULKAN_RUN_TESTS=OFF"
        "-DFETCHCONTENT_FULLY_DISCONNECTED=ON"
        "-DLLAMA_BUILD_SERVER=ON"
        "-DLLAMA_BUILD_TESTS=OFF"
        "-DLLAMA_BUILD_EXAMPLES=OFF"
        "-DLLAMA_BUILD_APP=OFF"
        "-DLLAMA_BUILD_UI=OFF"
        "-DLLAMA_USE_PREBUILT_UI=OFF"
        "-DLLAMA_CONNECT=OFF"
        "-DLLAMA_OPENSSL=OFF"
    ];

    meta.mainProgram = "llama-server";
}
