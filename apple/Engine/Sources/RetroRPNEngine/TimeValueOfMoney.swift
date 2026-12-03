import Foundation

enum TimeValueOfMoney {
    enum Variable: Int, CaseIterable {
        case periods, interest, present, payment, future
    }

    // The storage order is N, interest as a percentage, PV, PMT, FV.
    static func solve(_ variable: Variable, registers: [Double], begins: Bool) -> Double? {
        guard Variable.allCases.allSatisfy({ $0 == variable || registers[$0.rawValue].isFinite }) else { return nil }
        let n = registers[0]
        let rate = registers[1] / 100
        let pv = registers[2], pmt = registers[3], fv = registers[4]
        let result: Double
        if variable == .interest {
            guard let q = solveLogRate(periods: n, pv: pv, pmt: pmt, fv: fv, begins: begins) else { return nil }
            result = expm1(q) * 100
        } else {
            guard rate > -1 else { return nil }
            let q = log1p(rate)
            if variable == .periods {
                let payment = begins ? pmt * (1 + rate) : pmt
                let slope = rate * pv + payment
                guard slope != 0 else { return nil }
                let solved = rate == 0 ? -(pv + fv) / slope : log1p(-rate * (pv + fv) / slope) / q
                guard solved >= 0 else { return nil }
                result = FinancialMath.comparableTerm(solved)
            } else {
                guard n >= 0 else { return nil }
                let factors = coefficients(periods: n, logRate: q, begins: begins)
                switch variable {
                case .present: result = -(pmt * factors.payment + fv * factors.future) / factors.present
                case .payment: result = -(pv * factors.present + fv * factors.future) / factors.payment
                case .future: result = -(pv * factors.present + pmt * factors.payment) / factors.future
                default: return nil
                }
            }
        }
        return result.isFinite ? result : nil
    }

    private static func coefficients(periods: Double, logRate q: Double, begins: Bool)
        -> (present: Double, payment: Double, future: Double) {
        if q == 0 { return (1, periods, 1) }
        // Scale by the larger endpoint factor so the compounding term never overflows.
        if q > 0 {
            let annuity = -expm1(-periods * q) / (begins ? -expm1(-q) : expm1(q))
            return (1, annuity, exp(-periods * q))
        }
        let annuity = expm1(periods * q) / expm1(q)
        return (exp(periods * q), begins ? annuity * exp(q) : annuity, 1)
    }

    private static func solveLogRate(periods: Double, pv: Double, pmt: Double, fv: Double, begins: Bool) -> Double? {
        guard periods > 0 else { return nil }
        let scale = max(abs(pv), abs(pmt), abs(fv))
        guard scale > 0 else { return nil }
        let start = pv / scale, payment = pmt / scale, end = fv / scale
        // A conventional cash flow with one sign change has one rate. Avoid
        // selecting an arbitrary root for cash flows with multiple sign changes.
        let signs = [start + (begins ? payment : 0), periods > 1 ? payment : 0,
                     end + (begins ? 0 : payment)].filter { $0 != 0 }.map { $0 > 0 }
        guard zip(signs, signs.dropFirst()).filter({ $0 != $1 }).count == 1 else { return nil }

        func balance(_ q: Double) -> Double {
            let factors = coefficients(periods: periods, logRate: q, begins: begins)
            return start * factors.present + payment * factors.payment + end * factors.future
        }

        let atZero = balance(0)
        if abs(atZero) <= 1e-14 { return 0 }
        var distance = 1.0
        while distance <= 512 {
            for bound in [-min(distance, 36), distance] {
                let value = balance(bound)
                guard value.isFinite else { continue }
                if value == 0 && abs(bound) < 36 { return bound }
                guard value != 0, (value < 0) != (atZero < 0) else { continue }
                var same = 0.0, opposite = bound
                for _ in 0..<90 {
                    let mid = (same + opposite) / 2
                    let atMid = balance(mid)
                    if atMid == 0 { return mid }
                    if (atMid < 0) == (atZero < 0) { same = mid }
                    else { opposite = mid }
                }
                return (same + opposite) / 2
            }
            distance *= 2
        }
        return nil
    }
}
