#version 460 core

precision mediump float;

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec2 uLensCenter;
uniform float uLensRadius;
uniform float uStrength;
uniform float uIsDark;
uniform vec4 uTint;

out vec4 fragColor;

void main() {
  vec2 pos = FlutterFragCoord().xy;
  vec2 delta = pos - uLensCenter;
  float radius = max(uLensRadius, 1.0);
  float dist = length(delta);
  float r = dist / radius;

  if (r > 1.20 || uStrength <= 0.001) {
    fragColor = vec4(0.0);
    return;
  }

  // Soft outer elevation shadow beneath the floating droplet.
  if (r > 1.0) {
    float shadowFalloff = smoothstep(1.20, 1.0, r);
    float shadowAlpha = shadowFalloff * shadowFalloff * 0.22 * uStrength;
    fragColor = vec4(0.0, 0.0, 0.0, shadowAlpha);
    return;
  }

  vec2 dir = dist > 0.0001 ? (delta / dist) : vec2(0.0, -1.0);
  float z = sqrt(max(0.0, 1.0 - r * r));
  float fresnel = pow(1.0 - z, 2.5);

  // Subtle base glass tint calibrated for dark and light modes.
  vec3 baseGlass = mix(vec3(1.0), uTint.rgb, 0.22);
  float baseAlpha = mix(0.10, 0.14, uIsDark);

  // Chromatic aberration band along the curved outer meniscus.
  vec2 lightDir = normalize(vec2(-0.62, -0.78));
  float angleWeight = 0.55 + 0.45 * abs(dot(dir, vec2(0.75, -0.66)));
  float redBand = smoothstep(0.76, 0.97, r) * smoothstep(1.0, 0.90, r);
  float greenBand = smoothstep(0.79, 0.94, r) * smoothstep(0.99, 0.87, r);
  float blueBand = smoothstep(0.72, 0.90, r) * smoothstep(0.96, 0.83, r);
  vec3 chroma = vec3(
    redBand * 0.95,
    greenBand * 0.55,
    blueBand * 1.00
  ) * angleWeight * (0.42 + 0.18 * uIsDark);

  // Top-left primary specular highlight arc and bottom-right caustic bounce.
  float topLeftAlign = max(0.0, dot(dir, lightDir));
  float bottomRightAlign = max(0.0, dot(dir, -lightDir));
  float topArc = pow(topLeftAlign, 3.0) * smoothstep(0.50, 0.97, r);
  float bottomCaustic = pow(bottomRightAlign, 4.0) * smoothstep(0.62, 0.98, r) * 0.55;

  // Crisp outer specular rim line.
  float rimLine = smoothstep(0.91, 0.985, r) * smoothstep(1.0, 0.975, r);
  vec3 rimColor = mix(vec3(0.92, 0.96, 1.0), vec3(1.0), uIsDark);

  vec3 color = baseGlass * baseAlpha
      + chroma
      + rimColor * (topArc * 0.72 + bottomCaustic * 0.48 + rimLine * 0.58 + fresnel * 0.14);

  float alpha = clamp(
    (baseAlpha + fresnel * 0.24 + topArc * 0.45 + bottomCaustic * 0.28 + rimLine * 0.62 + length(chroma) * 0.35) * uStrength,
    0.0,
    0.92
  );

  // Premultiplied alpha required by Flutter FragmentShader.
  fragColor = vec4(clamp(color, 0.0, 1.0) * alpha, alpha);
}
