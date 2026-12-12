#include "PoolPhysics.h"
#include <algorithm>
#include <cmath>
#include <limits>

namespace pool420 {

namespace {

constexpr double kEps = 1e-9;
constexpr double kPi = 3.14159265358979323846;

Vec2 operator+(Vec2 a, Vec2 b) { return {a.x + b.x, a.y + b.y}; }
Vec2 operator-(Vec2 a, Vec2 b) { return {a.x - b.x, a.y - b.y}; }
Vec2 operator*(Vec2 a, double s) { return {a.x * s, a.y * s}; }

double Dot(Vec2 a, Vec2 b) { return a.x * b.x + a.y * b.y; }
double LenSq(Vec2 a) { return Dot(a, a); }
double Len(Vec2 a) { return std::sqrt(LenSq(a)); }

Vec2 Normalize(Vec2 a) {
    double l = Len(a);
    if (l < kEps) return {1.0, 0.0};
    return {a.x / l, a.y / l};
}

// Ray origin O, unit direction D vs circle center C, radius R.
// Returns smallest t > kEps or -1 if no intersection.
double RayCircleHit(Vec2 o, Vec2 d, Vec2 c, double r) {
    Vec2 oc = o - c;
    double b = Dot(oc, d);
    double cVal = Dot(oc, oc) - r * r;
    double disc = b * b - cVal;
    if (disc < 0.0) return -1.0;
    double sq = std::sqrt(disc);
    double t1 = -b - sq;
    if (t1 > 1e-6) return t1;
    return -1.0;
}

double PointToSegmentDistSq(Vec2 p, Vec2 a, Vec2 b) {
    Vec2 ab = b - a;
    double abLenSq = LenSq(ab);
    if (abLenSq < kEps) return LenSq(p - a);
    double t = std::clamp(Dot(p - a, ab) / abLenSq, 0.0, 1.0);
    Vec2 proj = a + ab * t;
    return LenSq(p - proj);
}

} // namespace

std::vector<Vec2> TableSpec::pockets() const {
    return {
        {0.0, 0.0},
        {width * 0.5, 0.0},
        {width, 0.0},
        {0.0, height},
        {width * 0.5, height},
        {width, height}
    };
}

PoolEngine::PoolEngine(const TableSpec& spec) : spec_(spec) {}

int PoolEngine::CheckPocketCapture(const Vec2& p) const {
    auto pks = spec_.pockets();
    double captureR = spec_.pocketRadius + spec_.ballRadius * 0.45;
    double captureR2 = captureR * captureR;
    for (size_t i = 0; i < pks.size(); ++i) {
        if (LenSq(p - pks[i]) <= captureR2) {
            return static_cast<int>(i);
        }
    }
    return -1;
}

bool PoolEngine::IsLineClearOfBalls(const Vec2& a,
                                    const Vec2& b,
                                    const std::vector<Ball>& balls,
                                    int ignoreId1,
                                    int ignoreId2,
                                    double clearanceRadius) const {
    double minR2 = clearanceRadius * clearanceRadius;
    for (const auto& ball : balls) {
        if (ball.pocketed || ball.group == BallGroup::Cue) continue;
        if (ball.id == ignoreId1 || ball.id == ignoreId2) continue;
        if (PointToSegmentDistSq(ball.pos, a, b) < minR2) {
            return false;
        }
    }
    return true;
}

void PoolEngine::TraceRailBounces(const Vec2& start,
                                  const Vec2& dirUnit,
                                  int maxBounces,
                                  double maxDist,
                                  std::vector<RaySegment>& outSegments,
                                  bool& outPocketed,
                                  int& outPocketIdx) const {
    outSegments.clear();
    outPocketed = false;
    outPocketIdx = -1;

    double minX = spec_.ballRadius;
    double maxX = spec_.width - spec_.ballRadius;
    double minY = spec_.ballRadius;
    double maxY = spec_.height - spec_.ballRadius;

    Vec2 cur = start;
    Vec2 dir = Normalize(dirUnit);
    double remaining = maxDist;

    for (int b = 0; b <= maxBounces && remaining > 1e-4; ++b) {
        double tx = std::numeric_limits<double>::infinity();
        double ty = std::numeric_limits<double>::infinity();
        if (dir.x > kEps) tx = (maxX - cur.x) / dir.x;
        else if (dir.x < -kEps) tx = (minX - cur.x) / dir.x;

        if (dir.y > kEps) ty = (maxY - cur.y) / dir.y;
        else if (dir.y < -kEps) ty = (minY - cur.y) / dir.y;

        double tRail = std::min(tx, ty);
        if (!std::isfinite(tRail) || tRail < 0.0) break;

        double step = std::min(tRail, remaining);
        Vec2 next = cur + dir * step;
        outSegments.push_back({cur, next});
        remaining -= step;

        int pk = CheckPocketCapture(next);
        if (pk >= 0) {
            outPocketed = true;
            outPocketIdx = pk;
            break;
        }

        if (step < tRail - 1e-6) {
            break; // Reached max distance before cushion
        }

        if (tx < ty - 1e-6) {
            dir.x = -dir.x;
        } else if (ty < tx - 1e-6) {
            dir.y = -dir.y;
        } else {
            dir.x = -dir.x;
            dir.y = -dir.y;
        }
        cur = next + dir * 1e-5;
    }
}

ShotPrediction PoolEngine::PredictShot(const Vec2& cuePos,
                                       double aimAngleRad,
                                       const std::vector<Ball>& balls,
                                       int maxCushionBounces,
                                       int maxObjectBounces) const {
    ShotPrediction pred;
    maxCushionBounces = std::clamp(maxCushionBounces, 0, 5);
    maxObjectBounces = std::clamp(maxObjectBounces, 0, 2);

    double minX = spec_.ballRadius;
    double maxX = spec_.width - spec_.ballRadius;
    double minY = spec_.ballRadius;
    double maxY = spec_.height - spec_.ballRadius;
    double combinedR = spec_.ballRadius * 2.0;

    Vec2 cur = cuePos;
    Vec2 dir = Normalize({std::cos(aimAngleRad), std::sin(aimAngleRad)});

    for (int bounce = 0; bounce <= maxCushionBounces; ++bounce) {
        // 1. Closest rail hit
        double tx = std::numeric_limits<double>::infinity();
        double ty = std::numeric_limits<double>::infinity();
        if (dir.x > kEps) tx = (maxX - cur.x) / dir.x;
        else if (dir.x < -kEps) tx = (minX - cur.x) / dir.x;

        if (dir.y > kEps) ty = (maxY - cur.y) / dir.y;
        else if (dir.y < -kEps) ty = (minY - cur.y) / dir.y;

        double tRail = std::min(tx, ty);
        if (!std::isfinite(tRail) || tRail < 0.0) break;

        // 2. Closest object ball hit before rail
        double tBall = std::numeric_limits<double>::infinity();
        const Ball* hitObj = nullptr;
        for (const auto& b : balls) {
            if (b.pocketed || b.group == BallGroup::Cue) continue;
            double th = RayCircleHit(cur, dir, b.pos, combinedR);
            if (th > 0.0 && th < tBall && th <= tRail) {
                tBall = th;
                hitObj = &b;
            }
        }

        if (hitObj != nullptr) {
            Vec2 ghost = cur + dir * tBall;
            pred.cuePath.push_back({cur, ghost});
            pred.hitBall = true;
            pred.hitBallId = hitObj->id;
            pred.ghostBall = ghost;

            // Object ball travels along impact normal (ghost -> hitObj->pos)
            Vec2 objDir = Normalize(hitObj->pos - ghost);
            TraceRailBounces(hitObj->pos, objDir, maxObjectBounces, spec_.width * 1.4,
                             pred.objectPath, pred.objectPocketed, pred.targetPocketIndex);

            // Cue ball tangent deflection line (90 deg to objDir, projecting incoming dir)
            double alongNormal = Dot(dir, objDir);
            Vec2 tangent = dir - objDir * alongNormal;
            if (Len(tangent) > 0.04) {
                bool cuePocketed = false;
                int cuePk = -1;
                TraceRailBounces(ghost, Normalize(tangent), 1, spec_.width * 0.55,
                                 pred.tangentPath, cuePocketed, cuePk);
                pred.scratchRisk = cuePocketed;
            }
            return pred;
        }

        // Hit cushion
        Vec2 hitPt = cur + dir * tRail;
        pred.cuePath.push_back({cur, hitPt});
        if (CheckPocketCapture(hitPt) >= 0) {
            pred.scratchRisk = true;
            return pred;
        }

        if (tx < ty - 1e-6) dir.x = -dir.x;
        else if (ty < tx - 1e-6) dir.y = -dir.y;
        else { dir.x = -dir.x; dir.y = -dir.y; }

        cur = hitPt + dir * 1e-5;
    }

    return pred;
}

PlannedShot PoolEngine::FindBestShot(const Vec2& cuePos,
                                     const std::vector<Ball>& balls,
                                     int targetGroupFilter,
                                     bool allowBankShots) const {
    PlannedShot best;
    best.score = -1e9;

    auto pks = spec_.pockets();
    double combinedR = spec_.ballRadius * 2.0;

    auto evaluateCandidate = [&](const Ball& target,
                                 int pocketIdx,
                                 Vec2 aimTargetForObj,
                                 bool isBank,
                                 int bankRailIdx) {
        Vec2 objToTarget = aimTargetForObj - target.pos;
        double distObj = Len(objToTarget);
        if (distObj < kEps) return;
        Vec2 objDir = objToTarget * (1.0 / distObj);

        // Ghost ball position behind target along -objDir
        Vec2 ghost = target.pos - objDir * combinedR;
        if (ghost.x < spec_.ballRadius || ghost.x > spec_.width - spec_.ballRadius ||
            ghost.y < spec_.ballRadius || ghost.y > spec_.height - spec_.ballRadius) {
            return;
        }

        Vec2 cueToGhost = ghost - cuePos;
        double distCue = Len(cueToGhost);
        if (distCue < kEps) return;
        Vec2 cueDir = cueToGhost * (1.0 / distCue);

        // Cut angle between cueDir and objDir
        double cosCut = std::clamp(Dot(cueDir, objDir), -1.0, 1.0);
        if (cosCut <= 0.17) return; // > ~80 deg cut is unreliable/impossible
        double cutDeg = std::acos(cosCut) * (180.0 / kPi);

        // Clear path cue -> ghost
        if (!IsLineClearOfBalls(cuePos, ghost, balls, target.id, -1, combinedR * 0.96)) {
            return;
        }
        // Clear path target -> pocket (for direct shots)
        if (!isBank && !IsLineClearOfBalls(target.pos, pks[pocketIdx], balls, target.id, -1, combinedR * 0.94)) {
            return;
        }

        double angleRad = std::atan2(cueDir.y, cueDir.x);
        ShotPrediction pred = PredictShot(cuePos, angleRad, balls, 2, isBank ? 1 : 0);
        if (!pred.hitBall || pred.hitBallId != target.id) return;
        if (!pred.objectPocketed) return;

        // Score higher for straighter cuts, shorter distances, direct over bank, and no scratch
        double score = 100.0;
        score -= cutDeg * 1.15;
        score -= (distCue + distObj) * 14.0;
        if (isBank) score -= 24.0;
        if (pred.scratchRisk) score -= 120.0;

        if (score > best.score) {
            best.valid = true;
            best.ballId = target.id;
            best.pocketIndex = pred.targetPocketIndex >= 0 ? pred.targetPocketIndex : pocketIdx;
            best.isBankShot = isBank;
            best.bankRailIndex = bankRailIdx;
            best.aimPoint = ghost;
            best.aimAngleRad = angleRad;
            best.cutAngleDeg = cutDeg;
            double totalDist = distCue + distObj;
            double cutFactor = 1.0 / std::max(0.35, cosCut);
            best.recommendedPower = std::clamp(0.28 + totalDist * 0.20 * cutFactor + (isBank ? 0.14 : 0.0), 0.22, 0.96);
            best.score = score;
            best.prediction = std::move(pred);
        }
    };

    for (const auto& b : balls) {
        if (b.pocketed || b.group == BallGroup::Cue) continue;
        if (targetGroupFilter >= 0 && static_cast<int>(b.group) != targetGroupFilter) continue;

        for (size_t pkIdx = 0; pkIdx < pks.size(); ++pkIdx) {
            // Direct shot
            evaluateCandidate(b, static_cast<int>(pkIdx), pks[pkIdx], false, -1);

            // 1-rail bank shots (mirror pocket across top/bottom/left/right cushion planes)
            if (allowBankShots) {
                const Vec2& pk = pks[pkIdx];
                double minX = spec_.ballRadius;
                double maxX = spec_.width - spec_.ballRadius;
                double minY = spec_.ballRadius;
                double maxY = spec_.height - spec_.ballRadius;

                Vec2 mirrored[4] = {
                    {pk.x, 2.0 * minY - pk.y}, // top rail
                    {pk.x, 2.0 * maxY - pk.y}, // bottom rail
                    {2.0 * minX - pk.x, pk.y}, // left rail
                    {2.0 * maxX - pk.x, pk.y}  // right rail
                };
                for (int rail = 0; rail < 4; ++rail) {
                    evaluateCandidate(b, static_cast<int>(pkIdx), mirrored[rail], true, rail);
                }
            }
        }
    }

    return best;
}

} // namespace pool420
