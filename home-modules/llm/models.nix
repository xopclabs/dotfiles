{ pkgs }:

{
    "qwen3-1.7b-q8" = pkgs.fetchurl {
        url = "https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf";
        hash = "sha256-BhtU2q3gdrXTNi2sJSZ40X2oxo8HVgvnCBjKzmWQyxo=";
    };

    "muse-glimmer-1.5-30b-q3" = pkgs.fetchurl {
        url = "https://huggingface.co/unsloth/Muse-Glimmer-1.5-30B-GGUF/resolve/3fd47b689ebdc2e160b537717cae869a85e1811a/Muse-Glimmer-1.5-30B-UD-Q3_K_XL.gguf";
        hash = "sha256-ilLCfiK4uHOR1gGjeboSLSfcfiO5esekd+heo0z45eA=";
    };
}
