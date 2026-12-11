#!/usr/bin/env bash
# يوم 8: مقاطع اختبار التصدير (export-e2e.yml). 7 ثواني، 30fps، خلفيات
# متدرجة ناعمة (غامقة للنص الأبيض وفاتحة للنص الأسود) + صوت.
set -euo pipefail
out=${1:-build/e2e_clips}
mkdir -p "$out"
cd "$out"
D=7
dark="gradients=s=%s:c0=0x0b1f2a:c1=0x1f3b2c:c2=0x2a1f3b:speed=0.02:r=30:d=$D"
light="gradients=s=%s:c0=0xf6f2e6:c1=0xe2dccb:c2=0xeef3f6:speed=0.02:r=30:d=$D"
# رمادي متوسط: الظل الأسود والأبيض بيبينوا الاثنين (قياس الظل بالفيديو الناتج).
mid="gradients=s=%s:c0=0x7c7c7c:c1=0x888888:c2=0x808080:speed=0.02:r=30:d=$D"
tone="sine=f=440:sample_rate=48000:d=$D"

mk() { # name size bg extra...
  local name=$1 size=$2 bg=$3; shift 3
  ffmpeg -hide_banner -loglevel error -y \
    -f lavfi -i "$(printf "$bg" "$size"),format=yuv420p" -f lavfi -i "$tone" \
    -c:v libx264 -preset veryfast -crf 20 -g 30 -pix_fmt yuv420p \
    -c:a aac -b:a 128k -shortest "$@" "$name"
}

mk portrait_dark.mp4 1080x1920 "$dark"
mk portrait_light.mp4 1080x1920 "$light"
mk portrait_mid.mp4 1080x1920 "$mid"
mk landscape_mid.mp4 1920x1080 "$mid"
mk landscape_dark.mp4 1920x1080 "$dark"
mk square_light.mp4 1080x1080 "$light"
# مخزّن أفقي 1920x1080 بعلامة دوران 90° → المستخدم بيشوفه عمودي 1080x1920.
mk land_for_rot.mp4 1920x1080 "$dark"
ffmpeg -hide_banner -loglevel error -y -display_rotation:v:0 90 -i land_for_rot.mp4 -c copy rot90_dark.mp4
rm land_for_rot.mp4
# أبعاد فردية: مش بهالتجربة. H.264/HEVC بـ 4:2:0 أبعادهم دايماً زوجية (حتى
# القص بالـ SPS بوحدات 2)، وVP8/VP9 بأبعاد فردية مفكك المحاكي (goldfish)
# رفضها. التقريب لزوجي (قص بكسل) مختبر بـ test/export، وبيتجرب على جوال حقيقي.
# ملف تلاوة منفصل (أطول من الفيديو: لازم ينقص على مدته).
ffmpeg -hide_banner -loglevel error -y -f lavfi -i "sine=f=660:sample_rate=44100:d=10" \
  -c:a aac -b:a 128k recite.m4a
# يوم 14: ملف تلاوة بفجوة صمت معروفة (3–4ث من أول الملف) لقياس تزامن الإزاحة:
# بإزاحة o تقع الفجوة على خط الناتج عند 3+o−بداية القص.
ffmpeg -hide_banner -loglevel error -y -f lavfi -i "sine=f=660:sample_rate=44100:d=10" \
  -af "volume=enable='between(t,3,4)':volume=0" -c:a aac -b:a 128k recite_gap.m4a

cat > cases.json <<'J'
[
  {"name": "portrait_white", "file": "portrait_dark.mp4", "color": "white"},
  {"name": "portrait_black_shadow", "file": "portrait_light.mp4", "color": "black", "shadow": true},
  {"name": "portrait_white_shadow_long", "file": "portrait_dark.mp4", "color": "white", "shadow": true, "long": true},
  {"name": "landscape_white_shadow", "file": "landscape_dark.mp4", "color": "white", "shadow": true},
  {"name": "square_black", "file": "square_light.mp4", "color": "black"},
  {"name": "rotated90_white", "file": "rot90_dark.mp4", "color": "white"},
  {"name": "cancel", "file": "portrait_dark.mp4", "color": "white", "cancel": true},
  {"name": "background_home", "file": "landscape_dark.mp4", "color": "white", "background": true},
  {"name": "shadow100_white_mid", "file": "portrait_mid.mp4", "color": "white", "shadowStrength": 1.0, "expectShadow": true},
  {"name": "shadow100_black_mid", "file": "portrait_mid.mp4", "color": "black", "shadowStrength": 1.0, "expectShadow": true},
  {"name": "shadow30_white_mid", "file": "portrait_mid.mp4", "color": "white", "shadowStrength": 0.3, "expectShadow": true},
  {"name": "moved_big_bg_names", "file": "landscape_mid.mp4", "color": "white", "shadowStrength": 1.0, "expectShadow": true, "bg": {"mode": "box", "opacity": 0.45}, "surahRef": true, "reciter": "الشيخ محمد", "moveAyah": [0.5, 0.15], "ayahScale": 1.3, "moveTafsir": [0.5, 0.7], "skipFirstRow": true},
  {"name": "per_segment_sizes", "file": "portrait_mid.mp4", "color": "white", "shadowStrength": 1.0, "expectShadow": true, "segmentScales": {"1": {"ayah": 1.5, "tafsir": 0.7}}, "skipFirstRow": true},
  {"name": "external_audio_amiri_full", "file": "portrait_dark.mp4", "audio": "recite.m4a", "color": "white", "font": "amiriQuran", "tafsir": "fullUnderEachPart"},
  {"name": "edited_manual_usertext", "file": "portrait_dark.mp4", "color": "white", "edited": true, "skipFirstRow": true},
  {"name": "trim_1_6", "file": "portrait_dark.mp4", "color": "white", "tools": {"trimStart": 1.0, "trimEnd": 6.0}},
  {"name": "audio_muted", "file": "portrait_dark.mp4", "color": "white", "tools": {"originalMuted": true}},
  {"name": "audio_low_30", "file": "portrait_dark.mp4", "color": "white", "tools": {"originalVolume": 0.3}, "audioLevel": true},
  {"name": "mix_recite_video", "file": "portrait_dark.mp4", "audio": "recite.m4a", "color": "white", "tools": {"originalVolume": 0.5, "recitationVolume": 0.8}, "audioLevel": true},
  {"name": "tracks_trim_cut_audio", "file": "portrait_dark.mp4", "audio": "recite.m4a", "color": "white", "tools": {"trimStart": 1.0, "trimEnd": 6.5, "originalVolume": 1.0, "recitationVolume": 1.0, "originalKeep": [[0, 3], [4.5, 7]], "recitationKeep": [[0, 4], [5, 7]]}, "audioKeep": true, "audioWindows": [[0.3, 1.7], [2.2, 2.8], [3.6, 3.9], [4.2, 5.3]]},
  {"name": "recitation_offset_late", "file": "portrait_dark.mp4", "audio": "recite_gap.m4a", "color": "white", "tools": {"originalMuted": true, "recitationVolume": 1.0, "trimStart": 0.5, "recitationOffset": 1.5}, "audioKeep": true, "audioWindows": [[0.2, 0.8], [1.3, 3.7], [4.2, 4.8], [5.3, 6.2]]},
  {"name": "recitation_offset_early_mix", "file": "portrait_dark.mp4", "audio": "recite_gap.m4a", "color": "white", "tools": {"originalVolume": 0.5, "recitationVolume": 1.0, "recitationOffset": -2.0}, "audioKeep": true, "audioWindows": [[0.2, 0.8], [1.2, 1.8], [2.3, 4.5]]},
  {"name": "translation_en_ayah_id_tafsir", "file": "portrait_dark.mp4", "color": "white", "translation": {"ayah": "en", "tafsir": "id"}, "compareBlocks": "portrait_white"},
  {"name": "quality_480_landscape", "file": "landscape_mid.mp4", "color": "white", "quality": 480},
  {"name": "darken_30_trim_mix", "file": "portrait_mid.mp4", "audio": "recite.m4a", "color": "white", "tools": {"trimStart": 0.8, "darken": 0.3, "originalVolume": 1.0, "recitationVolume": 1.0}, "audioLevel": true}
]
J
for f in *.mp4; do
  echo "== $f"; ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,r_frame_rate:stream_side_data=rotation -of compact "$f"
done
ls -la
