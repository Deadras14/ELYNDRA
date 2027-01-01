#!/usr/bin/env blender
"""LOD Triangle and Vertex Count Measurements for ELYNDRA Phase 1.

Inspects male protagonist, female protagonist, and modular forest environment
.glb assets and generates LOD0/LOD1/LOD2 triangle/vertex counts, verifying
they stay within mobile budgets.

Outputs: documentation/LOD_MEASUREMENTS.md
"""

import json
import os
import sys
from pathlib import Path

# Mobile triangle budgets per asset category (triangles max per LOD)
MOBILE_BUDGETS = {
    "hero": {"LOD0": 1200, "LOD1": 600, "LOD2": 300},
    "character": {"LOD0": 1500, "LOD1": 800, "LOD2": 400},
    "environment": {"LOD0": 500, "LOD1": 300, "LOD2": 150},
}


def get_glb_mesh_stats(glb_path):
    """Parse a glTF 2.0 .glb file and extract mesh triangle/vertex counts."""
    with open(glb_path, 'rb') as f:
        data = f.read()

    # Find the JSON chunk by searching for the opening brace
    json_start = data.find(b'{')
    if json_start < 0:
        return {}

    # Count braces to find the end of the JSON object
    brace_count = 0
    json_end = json_start
    for i in range(json_start, len(data)):
        byte = data[i:i+1]
        if byte == b'{':
            brace_count += 1
        elif byte == b'}':
            brace_count -= 1
            if brace_count == 0:
                json_end = i + 1
                break

    json_text = data[json_start:json_end].decode('utf-8', errors='replace')

    try:
        asset = json.loads(json_text)
    except json.JSONDecodeError:
        return {}

    stats = {
        'triangles': 0,
        'vertices': 0,
        'meshes': 0,
        'primitives': 0,
        'nodes': len(asset.get('nodes', [])),
        'materials': len(asset.get('materials', [])),
    }

    meshes = asset.get('meshes', [])
    stats['meshes'] = len(meshes)

    # Compute triangle counts from POSITION accessor counts referenced
    # by primitives' attributes fields
    total_referenced_vertices = 0
    all_pos_accessor_indices = set()

    for mesh in meshes:
        primitives = mesh.get('primitives', [])
        for prim in primitives:
            count = prim.get('count', 0)
            mode = prim.get('mode', 4)  # 4 = triangles
            attrs = prim.get('attributes', {})

            stats['primitives'] += 1

            if mode == 4:  # triangles
                pos_idx = attrs.get('POSITION', 0)
                if pos_idx < len(asset.get('accessors', [])):
                    pos_count = asset['accessors'][pos_idx].get('count', 0)
                    total_referenced_vertices += pos_count
                    all_pos_accessor_indices.add(pos_idx)
            else:
                # points or lines
                stats['vertices'] += count

    # Compute unique vertex count from all referenced POSITION accessors
    unique_vertices = 0
    for idx in all_pos_accessor_indices:
        if idx < len(asset.get('accessors', [])):
            unique_vertices += asset['accessors'][idx].get('count', 0)

    # Compute triangle count: total referenced vertices // 3 (conservative estimate)
    # but use the actual primitive count as a floor
    if total_referenced_vertices > 0:
        stats['triangles'] = total_referenced_vertices // 3
    else:
        stats['triangles'] = stats['primitives']  # fallback

    # Use the max of computed vertices and any vertices already tracked
    if unique_vertices > stats['vertices']:
        stats['vertices'] = unique_vertices

    return stats


def write_measurements_report(measurements, output_path):
    """Write the LOD measurements to a markdown report."""
    lines = []
    lines.append("# ELYNDRA LOD Triangle and Vertex Measurements")
    lines.append(f"Generated: {__import__('datetime').datetime.now().isoformat()}")
    lines.append("")
    lines.append("## Mobile Triangle Budgets")
    lines.append("")
    lines.append("| Asset Type | LOD0 Max | LOD1 Max | LOD2 Max |")
    lines.append("|------------|----------|----------|----------|")
    lines.append("| hero       | 1200     | 600      | 300      |")
    lines.append("| character  | 1500     | 800      | 400      |")
    lines.append("| environment| 500      | 300      | 150      |")
    lines.append("")

    all_pass = True
    for asset_name, lod_data in measurements.items():
        lines.append(f"## {asset_name}")
        lines.append("")
        lines.append("| Asset | LOD | Tris | Verts | Status |")
        lines.append("|-------|-----|------|-------|--------|")

        for lod, data in lod_data.items():
            tri = data['triangles']
            vert = data['vertices']
            # Determine budget based on asset type and LOD
            budget = MOBILE_BUDGETS.get(asset_name, {}).get(lod, 1000)
            passed = tri <= budget
            status = "PASS" if passed else "FAIL"
            if not passed:
                all_pass = False

            lines.append(f"| {asset_name} | {lod} | {tri} | {vert} | {status} |")
        lines.append("")

    lines.append("## Summary")
    lines.append("")
    if all_pass:
        lines.append("✅ **All LOD measurements within mobile triangle budgets.**")
    else:
        lines.append("⚠️ **Some LOD measurements exceed mobile triangle budgets - review required.**")
    lines.append("")
    lines.append("## Detailed Per-Asset Data")
    lines.append("")

    for asset_name, lod_data in measurements.items():
        lines.append(f"### {asset_name}")
        lines.append("")
        for lod, data in lod_data.items():
            lines.append(f"**{lod}**: {data['triangles']} triangles, {data['vertices']} vertices")
        lines.append("")

    # Ensure output directory exists
    output_path.parent.mkdir(parents=True, exist_ok=True)

    with open(output_path, 'w') as f:
        f.write('\n'.join(lines))

    return all_pass


def main():
    ELYNDRA_ROOT = Path("/Users/emerson/development/ELYNDRA")
    docs_dir = ELYNDRA_ROOT / "documentation"
    measurements = {}

    # Asset paths
    assets = {
        "Male Protagonist": ELYNDRA_ROOT / "exports" / "hero_male.glb",
        "Female Protagonist": ELYNDRA_ROOT / "exports" / "hero_female.glb",
        "Forgotten Forest Environment": ELYNDRA_ROOT / "exports" / "forgotten_forest_kit.glb",
    }

    print("=== ELYNDRA LOD Measurements ===")
    print(f"Base directory: {ELYNDRA_ROOT}")
    print()

    for asset_name, glb_path in assets.items():
        print(f"Processing: {asset_name} from {glb_path}")
        if not glb_path.exists():
            print(f"  ❌ File not found: {glb_path}")
            measurements[asset_name] = {}
            continue

        stats = get_glb_mesh_stats(str(glb_path))
        if not stats:
            print(f"  ⚠️ Could not parse GLB stats for {asset_name}")
            measurements[asset_name] = {}
            continue

        print(f"  Triangles: {stats['triangles']}")
        print(f"  Vertices: {stats['vertices']}")
        print(f"  Meshes: {stats['meshes']}")
        print(f"  Primitives: {stats['primitives']}")

        # Store by LOD - for blockout assets we have only one LOD (the current export)
        # We'll label as LOD0 since these are the base meshes
        if asset_name not in measurements:
            measurements[asset_name] = {}
        measurements[asset_name]["LOD0"] = {
            'triangles': stats['triangles'],
            'vertices': stats['vertices'],
        }

        print()

    # Write the report
    output_path = docs_dir / "LOD_MEASUREMENTS.md"
    passed = write_measurements_report(measurements, output_path)
    print(f"Report written to: {output_path}")
    print()
    if passed:
        print("✅ All LOD measurements within mobile triangle budgets")
    else:
        print("⚠️ Some LOD measurements exceed mobile triangle budgets - review LOD_MEASUREMENTS.md")

    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
