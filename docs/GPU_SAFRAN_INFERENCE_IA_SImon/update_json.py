import json
import sys
import os
import re

def get_legacy_format_string(fmt, dt):
    """
    Converts modern TRT Format & Datatype into the exact legacy 
    Format/Datatype string expected by TREX's _regionFormatDict.
    """
    if not fmt and not dt:
        return "Unknown format"
        
    # Map modern Datatype strings to legacy precision abbreviations
    dt_map = {
        "Float": "FP32",
        "Half": "FP16",
        "Int8": "Int8",
        "Int32": "Int32",
        "Int64": "Int64",
        "Bool": "BOOL",
        "BFloat16": "BFloat16",
        "FP8": "FP8",
        "FP4": "FP4"
    }
    dt_str = dt_map.get(dt, dt)

    # Remove the modern prefixes like "(Linear) " or "(NHWC4) "
    fmt_clean = re.sub(r'^\([^)]+\)\s*', '', fmt)

    # 1. Handle the strict edge cases mapped directly in TREX
    if fmt_clean == "Row major linear format":
        if dt_str == "FP32": return "Row major linear FP32"
        if dt_str == "FP16": return "Row major linear FP16 format"
        if dt_str == "Int32": return "Row major linear Int32"
        if dt_str == "Int8": return "Row major Int8 format"
        if dt_str == "BOOL": return "Row major linear BOOL"
        return f"Row major linear {dt_str} format"

    # 2. General replacement: inject the precision before the word 'format'
    # Example: "Channel major format" -> "Channel major FP32 format"
    if "format" in fmt_clean:
        return fmt_clean.replace("format", f"{dt_str} format", 1)

    # 3. Fallback
    return f"{fmt_clean} {dt_str}".strip()


def patch_trt_json(json_path, output_path=None):
    """
    Reads a TensorRT graph JSON, injects the missing 'Bindings' array, 
    and merges 'Format' and 'Datatype' keys to prevent TREX KeyErrors.
    """
    if output_path is None:
        output_path = json_path

    if not os.path.exists(json_path):
        print(f"Error: File '{json_path}' not found.")
        sys.exit(1)

    # 1. Load the JSON data
    with open(json_path, 'r') as f:
        try:
            data = json.load(f)
        except json.JSONDecodeError as e:
            print(f"Error reading JSON: {e}")
            sys.exit(1)

    # 2. Fix the missing "Bindings" array
    if "I/O Tensors" in data:
        data["Bindings"] = [tensor["Name"] for tensor in data["I/O Tensors"]]
        print(f"Successfully injected {len(data['Bindings'])} bindings.")
    else:
        print("Warning: 'I/O Tensors' section not found. Cannot inject Bindings.")

    # 3. Fix the missing "Format/Datatype" keys
    fixed_tensors = 0
    for layer in data.get("Layers", []):
        for io_type in ["Inputs", "Outputs"]:
            for tensor in layer.get(io_type, []):
                # If TREX's expected key is missing, create it
                fmt = tensor.get("Format", "")
                dt = tensor.get("Datatype", "")
                if fmt and dt:
                    tensor["Format/Datatype"] = get_legacy_format_string(fmt, dt)
                    fixed_tensors += 1

    if fixed_tensors > 0:
        print(f"Successfully injected 'Format/Datatype' into {fixed_tensors} tensors.")

    # 4. Write the updated JSON back to the file
    with open(output_path, 'w') as f:
        json.dump(data, f, indent=2)

    print(f"\nSaved patched file to: {output_path}")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python update_json.py <path_to_graph.json> [optional_output.json]")
        sys.exit(1)
    
    input_file = sys.argv[1]
    output_file = sys.argv[2] if len(sys.argv) > 2 else input_file
    
    patch_trt_json(input_file, output_file)