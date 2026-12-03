import Foundation

enum FinancialMath {
    static let cashFlowLimit = 512

    struct CivilDate {
        let year: Int
        let month: Int
        let day: Int

        private static func leap(_ year: Int) -> Bool {
            year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        }

        private static func monthLength(_ year: Int, _ month: Int) -> Int {
            if month == 2 { return leap(year) ? 29 : 28 }
            return [4, 6, 9, 11].contains(month) ? 30 : 31
        }

        private static func yearStart(_ year: Int) -> Int {
            let prior = year - 1
            return 365 * prior + prior / 4 - prior / 100 + prior / 400
        }

        var ordinal: Int {
            Self.yearStart(year) + (1..<month).reduce(day - 1) { $0 + Self.monthLength(year, $1) }
        }
        var number: Double { Double(year * 10_000 + month * 100 + day) }

        init?(_ number: Double) {
            guard let packed = Int(exactly: number), (10_101...99_991_231).contains(packed) else { return nil }
            year = packed / 10_000
            month = packed / 100 % 100
            day = packed % 100
            guard (1...12).contains(month), (1...Self.monthLength(year, month)).contains(day) else { return nil }
        }

        init?(ordinal: Int) {
            guard (0..<Self.yearStart(10_000)).contains(ordinal) else { return nil }
            var low = 1, high = 10_000
            while high - low > 1 {
                let middle = (low + high) / 2
                if Self.yearStart(middle) <= ordinal { low = middle }
                else { high = middle }
            }
            year = low
            var offset = ordinal - Self.yearStart(year)
            var m = 1
            while offset >= Self.monthLength(year, m) {
                offset -= Self.monthLength(year, m)
                m += 1
            }
            month = m
            day = offset + 1
        }

        func couponMonthsBefore(_ months: Int) -> Self? {
            let index = (year - 1) * 12 + month - 1 - months
            guard index >= 0 else { return nil }
            let y = index / 12 + 1, m = index % 12 + 1
            let end = Self.monthLength(y, m)
            let d = day == Self.monthLength(year, month) ? end : min(day, end)
            return Self(Double(y * 10_000 + m * 100 + d))
        }
    }

    static func dateAdd(_ date: Double, _ days: Double) -> Double {
        guard let start = CivilDate(date), let delta = Int(exactly: days), abs(days) <= 3_660_000 else { return .nan }
        return CivilDate(ordinal: start.ordinal + delta)?.number ?? .nan
    }

    static func dateDifference(_ first: Double, _ second: Double) -> Double {
        guard let start = CivilDate(first), let end = CivilDate(second) else { return .nan }
        return Double(end.ordinal - start.ordinal)
    }

    /// A solved term can sit one ulp under the integer the user entered.
    static func comparableTerm(_ n: Double) -> Double {
        let nearest = n.rounded()
        let tolerance = max(1e-8, abs(nearest) * 1e-9)
        return abs(n - nearest) <= tolerance ? nearest : n
    }

    static func amortize(registers: [Double], payments: Double, begins: Bool) -> (Double, Double, Double)? {
        let n = registers[0], rate = registers[1] / 100, pv = registers[2], pmt = registers[3]
        guard [n, rate, pv, pmt, payments].allSatisfy(\.isFinite), rate > -1,
              payments >= 0, payments <= comparableTerm(n), payments.rounded(.towardZero) == payments else { return nil }
        if payments == 0 { return (pv, 0, 0) }
        let q = log1p(rate)
        let growth = expm1(payments * q)
        let annuity = rate == 0 ? payments : growth / rate * (begins ? 1 + rate : 1)
        let balance = pv + pv * growth + pmt * annuity
        let principal = pv - balance
        let interest = -pmt * payments - principal
        return [balance, principal, interest].allSatisfy(\.isFinite) ? (balance, principal, interest) : nil
    }

    static func depreciation(method: Int, cost: Double, salvage: Double, life: Double,
                             year: Double, factor: Double) -> (Double, Double)? {
        guard [cost, salvage, life, year].allSatisfy(\.isFinite), cost >= salvage, salvage >= 0,
              life > 0, year >= 1, year <= life, [year, life].allSatisfy({ $0.rounded(.towardZero) == $0 }) else { return nil }
        let base = cost - salvage
        switch method {
        case 0: return (base / life, base * (1 - year / life))
        case 1:
            let remaining = (life - year) / life * ((life - year + 1) / (life + 1))
            return (base * (2 * ((life - year + 1) / life) / (life + 1)), base * remaining)
        default:
            guard factor.isFinite, factor > 0 else { return nil }
            let rate = min(1, factor / 100 / life)
            let before = max(salvage, cost * pow(1 - rate, year - 1))
            let after = max(salvage, before * (1 - rate))
            return (before - after, after - salvage)
        }
    }

    static func npv(_ flows: [Double], percent: Double) -> Double {
        guard !flows.isEmpty, percent.isFinite, percent > -100 else { return .nan }
        let discount = 1 / (1 + percent / 100)
        let value = flows.reversed().reduce(0) { $1 + $0 * discount }
        return value.isFinite ? value : .nan
    }

    static func irr(_ flows: [Double]) -> Double {
        let signs = flows.filter { $0 != 0 }.map { $0 > 0 }
        guard zip(signs, signs.dropFirst()).filter({ $0 != $1 }).count == 1,
              let scale = flows.map({ abs($0) }).max(), scale > 0 else { return .nan }
        guard let first = flows.firstIndex(where: { $0 != 0 }),
              let last = flows.lastIndex(where: { $0 != 0 }) else { return .nan }
        let scaled = flows[first...last].map { $0 / scale }
        return expm1(root { q in
            let factor = exp(-abs(q))
            if q >= 0 { return scaled.reversed().reduce(0) { $1 + $0 * factor } }
            return scaled.reduce(0) { $1 + $0 * factor }
        }) * 100
    }

    private static func root(_ residual: (Double) -> Double) -> Double {
        let atZero = residual(0)
        if atZero == 0 { return 0 }
        for bound in [-36.0, 36.0] {
            let edge = residual(bound)
            if edge.isNaN { continue }
            if edge == 0 { return bound }
            guard (edge < 0) != (atZero < 0) else { continue }
            var near = 0.0, far = bound
            for _ in 0..<100 {
                let mid = (near + far) / 2
                let value = residual(mid)
                if value.isNaN { return .nan }
                if value == 0 { return mid }
                if (value < 0) == (atZero < 0) { near = mid } else { far = mid }
            }
            return (near + far) / 2
        }
        return .nan
    }

    struct Bond {
        let coupons: Int
        let fraction: Double
        let coupon: Double

        init?(settlement: Double, maturity: Double, annualCoupon: Double) {
            guard let start = CivilDate(settlement), let end = CivilDate(maturity),
                  start.ordinal < end.ordinal, annualCoupon.isFinite, annualCoupon >= 0 else { return nil }
            var periods = max(1, (end.year * 12 + end.month - start.year * 12 - start.month) / 6)
            while let previous = end.couponMonthsBefore(6 * periods), previous.ordinal > start.ordinal {
                periods += 1
            }
            guard let previous = end.couponMonthsBefore(6 * periods),
                  let next = end.couponMonthsBefore(6 * (periods - 1)) else { return nil }
            coupons = periods
            fraction = Double(next.ordinal - start.ordinal) / Double(next.ordinal - previous.ordinal)
            coupon = annualCoupon / 2
        }

        var accrued: Double { coupon * (1 - fraction) }

        func cleanPrice(rate: Double) -> Double {
            guard rate.isFinite, rate > -1 else { return .nan }
            if coupons == 1 { return (100 + coupon) / (1 + rate * fraction) - accrued }
            let q = log1p(rate)
            let annuity = rate == 0 ? Double(coupons) : -expm1(-Double(coupons) * q) / -expm1(-q)
            let couponValue = coupon == 0 ? 0 : coupon * annuity
            return exp(-fraction * q) * (couponValue + 100 * exp(-Double(coupons - 1) * q)) - accrued
        }

        func yield(price: Double) -> Double {
            guard price.isFinite, price > 0 else { return .nan }
            return expm1(FinancialMath.root { cleanPrice(rate: expm1($0)) - price }) * 200
        }
    }
}
