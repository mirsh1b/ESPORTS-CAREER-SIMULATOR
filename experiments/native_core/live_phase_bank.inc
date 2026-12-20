// Match-owned LIVE phase coefficient expansion, op 60. No RNG, object access
// or persistent state. Input layout is versioned by the caller's V6/V7 gate.
// MatchPerformance, RankedModel, Match._round_terms and RoundV4 are the oracle.
namespace nr_live_phase {
constexpr int op = 60;
constexpr int header = 29;      // weapon/map/tactic offsets + 4 ordered weight vectors
constexpr int row = 58;         // 10 players; published snapshot only
constexpr int block = 63;       // three [19 power terms, ordinary contact], then 3 FAST contacts
constexpr int input_words = header + 10 * row;
constexpr int output_words = 10 * 4 * 2 * block;

bool compute(const double *p, int64_t n, PackedOutput &out) {
    if (n != input_words || !nr_cpu::bounded(p, n, 1e6)) return false;
    for (int i = 0; i < 10; ++i) {
        const double *r = p + header + i * row;
        if (!integer(r[12], 0, 4) || !integer(r[13], 0, 6)) return false;
    }
    for (int i = 0; i < 10; ++i) {
        const double *r = p + header + i * row;
        const double aim = r[0], reaction = r[1], crosshair = r[2], movement = r[3], spray = r[4];
        const double sense = r[5], positioning = r[6], utility = r[7], comm = r[8];
        const double skill = r[9], mastery = r[10], map_skill = r[11];
        const int role = int(r[12]), style = int(r[13]);
        const double variation = r[14], leader = r[15], familiarity = r[16], pro = r[17];
        const double variation_weight = std::clamp(1.0 + variation * 0.011 +
                std::max(0.0, variation - 24.0) * 0.025, 0.78, 1.70);
        for (int w = 0; w < 4; ++w) {
            const double *weights = p + 9 + 5*w;
            double mech = 0.0;
            mech += aim * weights[0]; mech += reaction * weights[1]; mech += crosshair * weights[2];
            mech += movement * weights[3]; mech += spray * weights[4];
            const double quality = mech / 0.55 * 0.8 + (sense + positioning) * 0.1;
            const double initiative = std::clamp(1.0 + (quality - 60.0) * 0.003, 0.85, 1.12);
            const double execution = (quality - 60.0) * 0.50;
            const double accuracy = (aim + reaction + positioning) / 300.0;
            for (int ct = 0; ct < 2; ++ct) {
                std::array<double,3> fast{};
                for (int ph = 0; ph < 3; ++ph) {
                    const bool first = ph == 0;
                    const double decision = sense * 0.065 + positioning * (ct ? 0.085 : 0.055)
                        + utility * 0.025 + comm * 0.025 + (ph == 2 ? sense * 0.03 : 0.0);
                    double prefix = 25.0 + mech * (0.53 / 0.55) + decision + map_skill * 0.08;
                    prefix += execution;
                    double sp = 0.0, sc = 1.0;
                    switch (style) {
                    case 0: sp = first ? 2.0 : -1.0; sc = first ? 1.38 : 1.22; break; // AGGRESSIVE
                    case 1: sp = w == 3 ? 6.0 : 0.0; sc = w == 3 ? 0.83 : 0.89; break;
                    case 3: sp = w == 2 ? 2.0 : 0.0; break; // RIFLE_PRECISION
                    case 4: sp = first ? 0.0 : 2.0; sc = first ? 0.85 : 1.02; break;
                    case 5: sc = first ? 0.86 : 1.03; break;
                    case 6: sc = 0.93; break;
                    }
                    double cw = 1.0;
                    switch (role) {
                    case 0: cw = first && !ct ? 1.50 : 1.05; break;
                    case 1: cw = first && ct ? 1.20 : 0.88; break;
                    case 2: cw = first ? 0.72 : 1.10; break;
                    case 3: cw = 1.12; break;
                    case 4: cw = 0.85; break;
                    }
                    // FAST's role multiplier precedes variation/style/initiative. Do not
                    // multiply the completed ordinary contact: rounding can differ.
                    const auto contact = [&](double role_weight) {
                        double v = role_weight * variation_weight * sc * (ct ? r[25+ph] : 1.0);
                        v *= initiative;
                        return v * r[52+ct*3+ph];
                    };
                    const double ordinary = contact(cw);
                    fast[ph] = role == 0 ? contact(cw*1.15) : ordinary;
                    out.append({prefix, p[w], sp, (mastery-skill)*0.30,
                        role == 0 && first ? 2.0+mastery*0.04+(reaction+movement)*0.05 : 0.0,
                        role == 1 && w == 3 ? 2.0+mastery*0.04+(reaction+positioning)*0.05 : 0.0,
                        role == 3 && w == 2 ? mastery*0.035+spray*0.05 : 0.0,
                        role == 2 ? mastery*0.02+utility*0.05 : 0.0,
                        leader, ct ? familiarity : 0.0, ct ? r[18+ph]+r[21+w] : 0.0,
                        ct ? p[4] : 0.0, ct ? p[5] : 0.0, p[6], p[7], p[8],
                        pro, r[28+(w*2+ct)*3+ph],
                        w == 3 ? (4.0+5.0*accuracy)*(first ? 1.0 : 0.65)*(ct ? 1.0 : 0.9) : 0.0,
                        ordinary});
                }
                out.append({fast[0],fast[1],fast[2]});
            }
        }
    }
    return out.complete();
}
} // namespace nr_live_phase
