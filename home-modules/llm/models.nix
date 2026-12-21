{ pkgs }:

{
    "qwen3-1.7b-q8" = pkgs.fetchurl {
        url = "https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf";
        hash = "sha256-BhtU2q3gdrXTNi2sJSZ40X2oxo8HVgvnCBjKzmWQyxo=";
    };
}
