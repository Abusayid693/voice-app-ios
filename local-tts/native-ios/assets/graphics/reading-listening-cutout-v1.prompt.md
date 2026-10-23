# HomeStart foreground cutout

Created with the built-in image-generation tool, background-extraction edit mode.
Input: `reading-listening-photo-v1.png` (preserved unchanged).
Output: `reading-listening-cutout-v1.png`, genuine RGBA transparency.
Runtime: `HomeStartReaderCutout.imageset/home-start-reader-cutout.png`, resized
to 960 × 1200 using sips while preserving alpha. The original photo remains available.

## Prompt

Use case: background-extraction. Edit target: the supplied realistic photo of a woman reading a coral book with ivory headphones. Remove ONLY the charcoal studio background, making it genuinely transparent with clean alpha around the hair, headphones and body. Preserve the exact person, facial features, expression, pose, book, hands, lighting, clothing, proportions and full framing. Keep original portrait aspect ratio and subject placement. No new objects, no blob, no text, no backdrop, no glow. This foreground will be composited in an iOS UI over a separately animated coral shape behind her head. Preserve delicate hair edges and the entire existing subject.

The coral shape is not baked into the photo. HomeStart uses DesignSystem/BlobShape
behind this foreground so the face, headphones and body stay unobscured.
