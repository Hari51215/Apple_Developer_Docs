#include <CoreImage/CoreImage.h>
using namespace metal;

// A Core Image color kernel: it sees one pixel at a time and returns one pixel.
// [[stitchable]] lets Core Image fuse it into the same GPU pass as the built-in filters
// around it. The target links it with "-framework CoreImage" (Other Metal Linker Flags).
extern "C" [[stitchable]] coreimage::sample_t duotone(coreimage::sample_t pixel,
                                                     float4 shadow,
                                                     float4 highlight,
                                                     float amount)
{
    // Samples arrive premultiplied by alpha; the tone mapping wants straight color.
    float4 color = coreimage::unpremultiply(pixel);
    float luma = dot(color.rgb, float3(0.2126, 0.7152, 0.0722));
    float3 toned = mix(shadow.rgb, highlight.rgb, luma);
    color.rgb = mix(color.rgb, toned, amount);
    return coreimage::premultiply(color);
}
