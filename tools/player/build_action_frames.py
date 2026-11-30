"""Slice the four action sets, four directions and four frames in the 8x8 atlas."""

from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[2]
ATLAS = "Assets/Sprites/Player/adventurer_actions.png"


def build():
    width, height = struct.unpack(">II", (ROOT / ATLAS).read_bytes()[16:24])
    lines = [
        '[gd_resource type="SpriteFrames" load_steps=66 format=3]',
        f'[ext_resource type="Texture2D" path="res://{ATLAS}" id="1"]',
    ]
    for row in range(8):
        for column in range(8):
            lines.extend(
                [
                    f'[sub_resource type="AtlasTexture" id="f_{column}_{row}"]',
                    'atlas = ExtResource("1")',
                    f"region = Rect2({column*width/8}, {row*height/8}, {width/8}, {height/8})",
                    "filter_clip = true",
                ]
            )
    animations = []
    for action_index, action in enumerate(["carry", "tired", "drop", "wave"]):
        for direction_index, direction in enumerate(["down", "left", "right", "up"]):
            row = action_index * 2 + direction_index // 2
            column = direction_index % 2 * 4
            frames = ", ".join(
                '{"duration": 1.0, "texture": SubResource("f_%d_%d")}'
                % (column + frame, row)
                for frame in range(4)
            )
            loop = "true" if action == "tired" else "false"
            animations.append(
                '{"frames": ['
                + frames
                + '], "loop": '
                + loop
                + ', "name": &"'
                + action
                + "_"
                + direction
                + '", "speed": 7.0}'
            )
    lines.extend(["[resource]", "animations = [" + ",\n".join(animations) + "]"])
    (ROOT / "Resources/Player/adventurer_actions.tres").write_text(
        "\n".join(lines) + "\n"
    )


if __name__ == "__main__":
    build()
