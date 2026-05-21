#version 150

uniform sampler2D depthtex0;

uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform float viewWidth;
uniform float viewHeight;
uniform float near;
uniform float far;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform int isEyeInWater;
uniform float blindness;
uniform float nightVision;

in vec2 texcoord;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

#define INFO Cyberspace // [Cyberspace Shaders]

// ========== SHADER OPTIONS ==========
#define LIDAR_ENABLED // [true false] Enable LiDAR point cloud
#define LIDAR_INTENSITY 0.6 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0] Point brightness
#define LIDAR_GRID 0.12 // [0.05 0.08 0.1 0.12 0.15 0.18 0.2 0.25 0.3 0.4 0.5] Grid size (blocks)
#define LIDAR_DENSITY 0.3 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0] Point density
#define LIDAR_LAYERS 6 // [1 2 3 4 5 6 7 8] Depth layers (more = denser near objects)

// ---- Iteration limit (raise with fade distances) ----
#define LIDAR_MAX_ITERATIONS 200 // [100 200 300 400 500 600 750 1000 1500 2000 3000 5000 7500 10000] DDA step limit

// ---- Fade distances ----
#define LIDAR_HORIZ_FADE 25.0 // [5.0 10.0 15.0 20.0 25.0 30.0 40.0 50.0 75.0 100.0 250.0 500.0 1000.0] Horizontal (X,Z) fade distance
#define LIDAR_VERT_FADE 15.0  // [5.0 10.0 15.0 20.0 25.0 30.0 40.0 50.0 75.0 100.0 250.0 500.0 1000.0] Vertical (Y) fade distance

// ---- Motion mode (commented = oscillating sine, uncommented = infinite directional flow) ----
//#define LIDAR_INFINITE_DRIFT // [true false] Infinite linear drift

// ---- Gentle motion (halves speed & amplitude for motion-sensitive users) ----
//#define LIDAR_SMOOTH // [true false] Gentle motion (reduces motion intensity)

// ---- Drift speeds (negative reverses direction) ----
#define LIDAR_HORIZ_SPEED 0.2 // [-10.0 -7.5 -5.0 -4.0 -3.0 -2.0 -1.5 -1.0 -0.75 -0.5 -0.35 -0.2 -0.1 0.0 0.1 0.2 0.3 0.35 0.5 0.75 1.0 1.5 2.0 3.0 4.0 5.0 7.5 10.0] Horizontal drift speed
#define LIDAR_VERT_SPEED 0.3   // [-10.0 -7.5 -5.0 -4.0 -3.0 -2.0 -1.5 -1.0 -0.75 -0.5 -0.35 -0.2 -0.1 0.0 0.1 0.2 0.3 0.35 0.5 0.75 1.0 1.5 2.0 3.0 4.0 5.0 7.5 10.0] Vertical bob speed

#define VIGNETTE // [true false] Cyberpunk vignette
#define GLITCH_INTENSITY 0.2 // Glitch amount (not exposed in UI)

// ---- Point color ----
#define LIDAR_R 0.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0] Point color red
#define LIDAR_G 0.5 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0] Point color green
#define LIDAR_B 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0] Point color blue

// ---- Background color ----
#define BG_R 0.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0] Background red
#define BG_G 0.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0] Background green
#define BG_B 0.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0] Background blue

// ========== HASH FUNCTIONS ==========

float hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec3 hash3D_vec3(vec3 p) {
    vec3 p3 = fract(p * vec3(0.1031, 0.11369, 0.13787));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xxy + p3.yzz) * p3.zyx);
}

// ========== WORLD POSITION RECONSTRUCTION ==========

vec3 getWorldPos(vec2 uv, float depth) {
    vec4 ndc = vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
    vec4 viewPos = gbufferProjectionInverse * ndc;
    if (abs(viewPos.w) < 0.00001) return vec3(0.0, -1000.0, 0.0);
    viewPos.xyz /= viewPos.w;
    vec4 worldPos = gbufferModelViewInverse * vec4(viewPos.xyz, 1.0);
    return worldPos.xyz + cameraPosition;
}

// ========== VIGNETTE ==========
vec3 cyberVignette(vec2 uv, vec3 col) {
    vec2 c = uv - 0.5;
    float v = 1.0 - dot(c, c) * 2.5;
    v = clamp(v, 0.0, 1.0);
    v = pow(v, 0.4);
    vec3 edge = vec3(0.4, 0.0, 0.6) * (1.0 - v) * 0.25;
    return col * v + edge;
}

// ========== TRUE 3D DDA POINT CLOUD ==========
vec4 getLidarCloud(vec3 cameraPos, vec3 viewDir, float time, vec3 baseColor,
                    mat4 gbufferModelView, mat4 gbufferProjection) {
    float gridSize = LIDAR_GRID;
    float invGrid = 1.0 / gridSize;
    float thickness = gridSize * float(LIDAR_LAYERS);
    float margin = gridSize * 2.0;
    float shellThickness = margin + thickness;

    float maxScanDist = max(LIDAR_HORIZ_FADE, LIDAR_VERT_FADE);
    float startT = 0.3;

    vec3 O = cameraPos + startT * viewDir;
    vec3 D = viewDir;

    vec3 rO = O * invGrid;
    vec3 cell = floor(rO);
    vec3 stepDir = sign(D);

    vec3 safeD = D;
    if (abs(safeD.x) < 0.00001) safeD.x = 0.00001;
    if (abs(safeD.y) < 0.00001) safeD.y = 0.00001;
    if (abs(safeD.z) < 0.00001) safeD.z = 0.00001;

    vec3 tDelta = abs(gridSize / safeD);

    vec3 tMax;
    tMax.x = (D.x > 0.0) ? (cell.x + 1.0 - rO.x) * tDelta.x : (rO.x - cell.x) * tDelta.x;
    tMax.y = (D.y > 0.0) ? (cell.y + 1.0 - rO.y) * tDelta.y : (rO.y - cell.y) * tDelta.y;
    tMax.z = (D.z > 0.0) ? (cell.z + 1.0 - rO.z) * tDelta.z : (rO.z - cell.z) * tDelta.z;

    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), D));
    if (length(right) < 0.01) right = vec3(1.0, 0.0, 0.0);
    vec3 up = cross(D, right);

    vec3 accumColor = vec3(0.0);
    float accumWeight = 0.0;

    float tCurrent = startT;

    // Motion intensity scaler (reduced when LIDAR_SMOOTH is on)
    float motionScale = 1.0;
    #ifdef LIDAR_SMOOTH
        motionScale = 0.5;
    #endif

    for (int i = 0; i < LIDAR_MAX_ITERATIONS; i++) {
        if (tCurrent > maxScanDist || accumWeight >= 0.99) break;

        vec3 cellCenterBase = (cell + vec3(0.5)) * gridSize;
        float distToCam = length(cellCenterBase - cameraPos);

        // ---- Project cell to screen space ----
        vec4 viewPos = gbufferModelView * vec4(cellCenterBase - cameraPos, 1.0);
        vec4 clipPos = gbufferProjection * viewPos;

        bool cellVisible = true;
        if (clipPos.w <= 0.0) cellVisible = false;

        vec3 ndc = clipPos.xyz / clipPos.w;
        vec2 cellUV = ndc.xy * 0.5 + 0.5;
        if (cellUV.x < 0.0 || cellUV.x > 1.0 || cellUV.y < 0.0 || cellUV.y > 1.0 || ndc.z < -1.0 || ndc.z > 1.0)
            cellVisible = false;

        if (cellVisible) {
            float cellDepth = textureLod(depthtex0, cellUV, 0.0).r;
            bool isSky = cellDepth >= 1.0;

            if (!isSky) {
                vec3 surfWorldPos = getWorldPos(cellUV, cellDepth);
                float distToSurface = length(cellCenterBase - surfWorldPos);
                float surfDistFromCam = length(surfWorldPos - cameraPos);

                bool nearSurface = distToSurface < shellThickness;
                bool occluded = distToCam > surfDistFromCam + gridSize * 0.5;

                if (nearSurface && !occluded) {
                    vec3 randVal = hash3D_vec3(cell * 437.58 + vec3(123.45, 678.90, 111.22));

                    float t = clamp(1.0 - distToCam / maxScanDist, 0.0, 1.0);
                    float densityFactor = LIDAR_DENSITY * t * t * t;

                    if (randVal.x < densityFactor) {
                        // ---- MODIFIED: infinite drift with boundary fade ----
                        vec3 floatOffset = vec3(0.0);
                        float boundaryFade = 1.0;

                        #ifdef LIDAR_INFINITE_DRIFT
                            // Constant-velocity flow. Amplitude is kept small (0.025 blocks)
                            // so points stay inside the projection square and don't get culled.
                            // Negative speed reverses flow direction.
                            float hz = time * LIDAR_HORIZ_SPEED * 0.25 * motionScale;
                            float vt = time * LIDAR_VERT_SPEED * 0.25 * motionScale;
                            float driftAmp = 0.025 * motionScale;

                            float phX = fract(hz + randVal.x);
                            float phZ = fract(hz + randVal.z);
                            float phY = fract(vt + randVal.y);

                            floatOffset.x = (phX - 0.5) * driftAmp;
                            floatOffset.z = (phZ - 0.5) * driftAmp;
                            floatOffset.y = (phY - 0.5) * driftAmp;

                            // Smooth alpha fade near wrap boundary so the reset is invisible
                            const float fadeWidth = 0.12;
                            float fX = 1.0, fZ = 1.0, fY = 1.0;

                            if (phX < fadeWidth) fX = smoothstep(0.0, fadeWidth, phX);
                            else if (phX > 1.0 - fadeWidth) fX = 1.0 - smoothstep(1.0 - fadeWidth, 1.0, phX);

                            if (phZ < fadeWidth) fZ = smoothstep(0.0, fadeWidth, phZ);
                            else if (phZ > 1.0 - fadeWidth) fZ = 1.0 - smoothstep(1.0 - fadeWidth, 1.0, phZ);

                            if (phY < fadeWidth) fY = smoothstep(0.0, fadeWidth, phY);
                            else if (phY > 1.0 - fadeWidth) fY = 1.0 - smoothstep(1.0 - fadeWidth, 1.0, phY);

                            boundaryFade = fX * fZ * fY;

                            // Sub-pixel micro-jitter breaks perfect mechanical regularity
                            floatOffset += sin(time * 2.5 + randVal * 4.71) * 0.004 * motionScale;
                        #else
                            // Oscillating sine drift
                            floatOffset.xz = sin(time * LIDAR_HORIZ_SPEED * motionScale + randVal.xz * 6.283) * 0.015 * motionScale;
                            floatOffset.y  = sin(time * LIDAR_VERT_SPEED * motionScale + randVal.y * 6.283) * 0.015 * motionScale;
                        #endif

                        vec3 radialJitter = (randVal - 0.5) * gridSize * 0.6;
                        vec3 particlePos = cellCenterBase + floatOffset + radialJitter;

                        float tProj = dot(particlePos - cameraPos, D);

                        if (tProj > 0.2) {
                            vec3 projPos = cameraPos + tProj * D;
                            vec3 V = projPos - particlePos;

                            float x = dot(V, right);
                            float y = dot(V, up);

                            float squareSize = gridSize * 0.28;
                            float distToSquare = max(abs(x), abs(y));

                            if (distToSquare < squareSize * 1.5) {
                                float core = 1.0 - smoothstep(squareSize * 0.75, squareSize, distToSquare);
                                float glow = exp(-distToSquare * 4.0 / squareSize);
                                float intensity = clamp(core + 0.4 * glow, 0.0, 1.0);

                                // ---- Separate horizontal & vertical fade ----
                                float horizDist = length(vec2(cellCenterBase.x - cameraPos.x, cellCenterBase.z - cameraPos.z));
                                float vertDist  = abs(cellCenterBase.y - cameraPos.y);

                                float nearClip = smoothstep(0.0, 0.5, distToCam);
                                float horizFade = 1.0 - smoothstep(LIDAR_HORIZ_FADE * 0.30, LIDAR_HORIZ_FADE, horizDist);
                                float vertFade  = 1.0 - smoothstep(LIDAR_VERT_FADE  * 0.30, LIDAR_VERT_FADE,  vertDist);
                                float distFade = nearClip * horizFade * vertFade;

                                // MODIFIED: apply boundary fade so wraps are invisible
                                float alpha = intensity * LIDAR_INTENSITY * distFade * boundaryFade;

                                accumColor += baseColor * alpha;
                                accumWeight += alpha;
                            }
                        }
                    }
                }
            }
        }

        // DDA Advance
        if (tMax.x < tMax.y) {
            if (tMax.x < tMax.z) { cell.x += stepDir.x; tCurrent = tMax.x; tMax.x += tDelta.x; }
            else { cell.z += stepDir.z; tCurrent = tMax.z; tMax.z += tDelta.z; }
        } else {
            if (tMax.y < tMax.z) { cell.y += stepDir.y; tCurrent = tMax.y; tMax.y += tDelta.y; }
            else { cell.z += stepDir.z; tCurrent = tMax.z; tMax.z += tDelta.z; }
        }
    }

    accumColor = accumColor / (1.0 + accumColor * 0.15);
    return vec4(accumColor, 1.0);
}

// ========== MAIN ==========

void main() {
    vec3 result = vec3(BG_R, BG_G, BG_B);

    #ifdef LIDAR_ENABLED
    mat4 gbufferModelView = inverse(gbufferModelViewInverse);
    mat4 gbufferProjection = inverse(gbufferProjectionInverse);

    vec3 farWorldPos = getWorldPos(texcoord, 1.0);
    vec3 viewDir = normalize(farWorldPos - cameraPosition);
    vec3 baseLidarColor = vec3(LIDAR_R, LIDAR_G, LIDAR_B);

    vec4 cloud = getLidarCloud(cameraPosition, viewDir, frameTimeCounter, baseLidarColor,
                               gbufferModelView, gbufferProjection);
    result += cloud.rgb;

    if (GLITCH_INTENSITY > 0.0) {
        float shift = step(0.98, hash(vec2(frameTimeCounter * 2.0, 0.0))) * GLITCH_INTENSITY * 0.5;
        result.r *= 1.0 + shift * 0.5;
        result.b *= 1.0 + shift * 0.5;
    }
    #endif

    #ifdef VIGNETTE
    result = cyberVignette(texcoord, result);
    #endif

    if (isEyeInWater == 1) result *= vec3(0.6, 0.8, 1.0);
    if (blindness > 0.0) result *= 1.0 - blindness * 0.8;
    if (nightVision > 0.0) result = mix(result, result * vec3(0.7, 1.0, 0.7), nightVision * 0.3);

    color = vec4(result, 1.0);
}