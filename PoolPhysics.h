#pragma once
#include <cstdint>
#include <vector>

namespace pool420 {

struct Vec2 {
    double x = 0.0;
    double y = 0.0;
};

enum class BallGroup : int {
    Cue = 0,
    Solid = 1,
    Stripe = 2,
    EightBall = 3
};

struct Ball {
    int id = 0;
    Vec2 pos{};
    BallGroup group = BallGroup::Solid;
    bool pocketed = false;
};

struct TableSpec {
    // Normalized table coordinate system:
    // x in [0.0, width], y in [0.0, height], standard 2:1 pool table.
    double width = 2.0;
    double height = 1.0;
    double ballRadius = 0.0285;
    double pocketRadius = 0.068;

    std::vector<Vec2> pockets() const;
};

struct RaySegment {
    Vec2 start{};
    Vec2 end{};
};

struct ShotPrediction {
    std::vector<RaySegment> cuePath;       // Cue ball path up to first hit or cushion bounces
    bool hitBall = false;
    int hitBallId = -1;
    Vec2 ghostBall{};                      // Cue ball center at impact
    std::vector<RaySegment> objectPath;    // Struck object ball trajectory (with optional rebound)
    std::vector<RaySegment> tangentPath;   // Cue ball 90-deg stun deflection line
    bool objectPocketed = false;
    int targetPocketIndex = -1;
    bool scratchRisk = false;
};

struct PlannedShot {
    bool valid = false;
    int ballId = -1;
    int pocketIndex = -1;
    bool isBankShot = false;
    int bankRailIndex = -1;                // 0=top, 1=bottom, 2=left, 3=right
    Vec2 aimPoint{};                       // Ghost ball target point
    double aimAngleRad = 0.0;
    double cutAngleDeg = 0.0;
    double recommendedPower = 0.5;         // [0.15 .. 1.0]
    double score = 0.0;
    ShotPrediction prediction;
};

class PoolEngine {
public:
    explicit PoolEngine(const TableSpec& spec = TableSpec{});

    const TableSpec& spec() const { return spec_; }

    // Predict full cue shot, multi-cushion bounces, object ball trajectory,
    // tangent deflection line, and scratch warning.
    ShotPrediction PredictShot(const Vec2& cuePos,
                               double aimAngleRad,
                               const std::vector<Ball>& balls,
                               int maxCushionBounces = 3,
                               int maxObjectBounces = 1) const;

    // Evaluate all candidate balls x 6 pockets (direct + optional 1-rail bank shots),
    // verifying clear line-of-sight and avoiding scratches.
    PlannedShot FindBestShot(const Vec2& cuePos,
                             const std::vector<Ball>& balls,
                             int targetGroupFilter, // -1 = all non-cue, else BallGroup int
                             bool allowBankShots = true) const;

private:
    TableSpec spec_;

    bool IsLineClearOfBalls(const Vec2& a,
                            const Vec2& b,
                            const std::vector<Ball>& balls,
                            int ignoreId1,
                            int ignoreId2,
                            double clearanceRadius) const;

    int CheckPocketCapture(const Vec2& p) const;

    void TraceRailBounces(const Vec2& start,
                          const Vec2& dirUnit,
                          int maxBounces,
                          double maxDist,
                          std::vector<RaySegment>& outSegments,
                          bool& outPocketed,
                          int& outPocketIdx) const;
};

} // namespace pool420
