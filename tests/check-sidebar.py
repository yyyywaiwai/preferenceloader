"""Check the visible bottom of the Settings sidebar in a vphone ui.tree dump."""
import json
import sys

expected = sys.argv[1:]
if not expected:
    sys.exit("Pass the expected tweak labels in display order.")

elements = json.load(sys.stdin)["result"]["elements"]
rows = sorted((e for e in elements if e["identifier"].startswith("PreferenceLoader.")),
              key=lambda e: e["frame"]["y"])
labels = [e["label"] for e in rows]
assert labels == expected, f"Expected {expected}, found {labels}"

column = rows[0]["x"]
native = [e for e in elements if e["identifier"].startswith("com.apple.settings.")
          and e["visible"] and abs(e["x"] - column) < 1]
assert native, "No native Settings rows in the same column"
selected = [e["label"] for e in native + rows if e["traits"] & 8]  # UIAccessibilityTraitSelected
assert len(selected) <= 1, f"Multiple selections: {selected}"
bottom = max(e["frame"]["y"] + e["frame"]["height"] for e in native)
for row in rows:
    assert row["visible"] and row["enabled"] and row["clickable"], row
    assert abs(row["x"] - column) < 1 and row["frame"]["y"] >= bottom, row
    bottom = row["frame"]["y"] + row["frame"]["height"]
print("Settings sidebar OK:", " → ".join(labels))
