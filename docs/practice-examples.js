// Guided examples use factory operations so saved keypad edits cannot change the results.
const GUIDED_PRACTICE_GROUPS = (() => {
  const op = (key, shift) => ({ key, shift });
  const special = (key, label, code, shift) => ({ key, label, code, shift });
  const example = (page, title, steps, formula, answer, note) => {
    let count = 0;
    const ends = steps.map(step => count += typeof step === "string" ? step.length : 1);
    const at = (index, term) => String.raw`\htmlClass{at${ends[index]}}{${term}}`;
    return { page, title, steps, tex: formula(at), answer, note };
  };
  const financial = (...args) => example("Financial", ...args);
  const advanced = (...args) => example("Advanced", ...args);
  const conversion = (...args) => example("Conversions", ...args);
  const clear = op(14, "H");
  const clearTVM = op(6, "F");
  const storeN = op(0, "G"), storeRate = op(1, "G"), storePV = op(2, "G"), storePayment = op(3, "G");
  const depreciationInputs = "1000E100E5E1";
  const bondDates = "20260101E20270101";
  const samples = [clear, "0E2", op(0, "GH"), "0E4", op(0, "GH"), "0E6", op(0, "GH"), "0E4", op(1, "GH")];
  return [
    { title: "Everyday conversions", problems: [
      conversion("Celsius and Fahrenheit", ["100", op(5, "F"), op(5, "G")],
        at => String.raw`${at(0, "100^\\circ\\mathrm C")}\to${at(1, "212^\\circ\\mathrm F")}\to${at(2, "100^\\circ\\mathrm C")}`,
        "212 °F, then 100 °C", "On Conversions, press `F`, then `×`, for Fahrenheit, or `G`, then `×`, for Celsius."),
      conversion("Milliliters and US cups", ["1", op(7, "G"), op(7, "F")],
        at => String.raw`${at(0, "1\\;\\mathrm{cup}")}\to${at(1, "236.5882365\\;\\mathrm{mL}")}\to${at(2, "1\\;\\mathrm{cup}")}`,
        "About 236.588 mL, then 1 US cup", "Press `G`, then `5`, for milliliters, or `F`, then `5`, for US cups."),
      conversion("Tip and total", ["80", {...special(10, "Tip", null, "G"), conversion: {label:"Tip", scale:0.15, offset:0, keepsInput:true}}, "+", "80", {...special(10, "Tot", null, "F"), conversion: {label:"Total", scale:1.15, offset:0}}],
        at => String.raw`${at(0, "80")}+\underbrace{${at(1, "80\\cdot 0.15")}}_{\text{tip}}=${at(2, "92")}\qquad${at(4, "\\text{Total}=92")}`,
        "12 tip and 92 total", "At the factory 15% rate, `G`, then `−`, puts the tip in X and keeps the bill in Y. Add them, or press `F`, then `−`, to get the total directly."),
      conversion("Euros and US dollars", ["100",
        {...special(12, "$", null, "F"), conversion: {label:"USD", scale:1.1, offset:0}},
        {...special(12, "€", null, "G"), conversion: {label:"EUR", scale:1/1.1, offset:0}}],
        at => String.raw`${at(0, "100\\;\\mathrm{EUR}")}\to${at(1, "110\\;\\mathrm{USD}")}\to${at(2, "100\\;\\mathrm{EUR}")}`,
        "110 USD, then 100 EUR", "This worked example uses a sample rate of 1.10 USD per EUR. On Conversions, press `F`, then `2`, for dollars, or `G`, then `2`, for euros. Automatic rates can differ."),
    ]},
    { title: "Memory, angles, and display", problems: [
      example("Classic", "Store and recall register 3",
        ["42", special(15, "Hold ST", 78, "G"), "3", op(14, "G"), special(15, "Hold RC", 79, "F"), "3"],
        at => String.raw`${at(0, "42")}\xrightarrow{${at(2, "\\mathrm{ST}_3")}}\boxed{42}\qquad${at(3, "0")}\xrightarrow{${at(5, "\\mathrm{RC}_3")}}\boxed{42}`,
        "42 recalled from register 3", "Press `G`, hold `+`, then press `3`. Clear X with `G` then `ENTER`. Press `F`, hold `+`, then press `3` to recall. Find the value in ST*."),
      advanced("Degrees and radians", ["180", op(1, "H"), op(0, "H")],
        at => String.raw`${at(0, "180^\\circ")}\to${at(1, "\\pi\\;\\mathrm{rad}")}\to${at(2, "180^\\circ")}`,
        "π radians, then 180°", "On Advanced, press `H`, then `7`, to convert degrees to radians. Press `H`, then `÷`, to go back."),
      advanced("Rectangular and polar coordinates", ["4E3", op(2, "H"), op(3, "H")],
        at => String.raw`${at(0, "(3,4)")}\to${at(1, "(5,\\arctan(4/3))")}\to${at(2, "(3,4)")}`,
        "Radius 5, then X = 3 and Y = 4", "Enter y first, then x. `H`, then `8`, returns radius in X and angle in Y, in your current angle unit. Press `H`, then `9`, to convert back."),
      advanced("FIX 2 and ALL", ["3E16÷", op(98, "F"), "2", op(98, "F"), "."],
        at => String.raw`${at(0, "3/16=0.1875")}\xrightarrow{\mathrm{FIX}\;2}${at(2, "0.19")}\xrightarrow{\mathrm{ALL}}${at(4, "0.1875")}`,
        "0.1875, displayed as 0.19, then 0.1875", "`F` then `H` opens FIX. Press `2` for two decimal places. Press `F`, `H`, then `.` to restore automatic formatting. The stored value stays 0.1875."),
    ]},
    { title: "Statistics", problems: [
      advanced("Add and remove samples, then find the mean", [...samples, op(2, "GH")],
        at => String.raw`${at(2, "2")},\;${at(4, "4")},\;${at(6, "6")}\xrightarrow{\Sigma^-\;4}${at(8, "\\{2,6\\}")}\to${at(9, "\\bar{x}=4")}`,
        "Mean 4 from two remaining samples", "Press `H`, then `ENTER`, to clear the stack and statistics. For each x, enter 0 for y. Press `G`, `H`, then `÷` to add. Use `G`, `H`, then `7` to remove 4, and `G`, `H`, then `8` for the mean."),
      advanced("Sample standard deviation", [...samples, op(5, "GH")],
        at => String.raw`${at(2, "2")},\;${at(4, "4")},\;${at(6, "6")}\xrightarrow{\Sigma^-\;4}${at(8, "\\{2,6\\}")}\to${at(9, "s_x=\\sqrt{8}")}`,
        "Sample standard deviation ≈ 2.828427", "Clear with `H` then `ENTER`, add 2, 4, and 6, then remove 4. `G`, `H`, then `×` reports sample standard deviation, which divides the squared deviations by n − 1."),
      advanced("Paired data and ŷ prediction",
        [clear, "12E1", op(0, "GH"), "14E2", op(0, "GH"), "16E3", op(0, "GH"), op(2, "GH"), "4", op(3, "GH")],
        at => String.raw`\begin{gathered}${at(2, "(1,12)")},\;${at(4, "(2,14)")},\;${at(6, "(3,16)")}\\[.35em]${at(7, "\\bar{x}=2,\\;\\bar{y}=14")}\\[.35em]${at(8, "x=4")}\;\longrightarrow\;${at(9, "\\hat{y}=18")}\end{gathered}`,
        "Mean distance 2 mi and mean fare $14. Predicted fare at 4 mi is $18.",
        "Suppose a cab costs $12 for 1 mile, $14 for 2 miles, and $16 for 3 miles. Distance is x and fare is y. Clear with `H`, then `ENTER`. For each trip, enter its fare, press `ENTER`, and enter its distance. Press `G`, `H`, then `÷` to add the pair. Tap the calculator display to open the expanded registers. Stats shows the separate x and y sums and the sum of xy. Press `G`, `H`, then `8` to get mean distance in X and mean fare in Y. Open Main in the expanded display to read both. Back on the keypad, enter 4 and press `G`, `H`, then `9`. The predicted fare appears in X. Y now holds the correlation, which is 1 for these points."),
    ]},
    { title: "Financial planning", problems: [
      financial("Future value of regular savings",
        [clearTVM, "3", storeN, "5", storeRate, "1000±", storePV, "100±", storePayment, op(5, "F")],
        at => String.raw`${at(6, "1000")}(1+${at(4, "0.05")})^{${at(2, "3")}}+${at(8, "100")}(1+1.05+1.05^2)=${at(9, "1472.875")}`,
        "Future value 1,472.875", "On the Financial keypad, press `F`, then `4`, to zero the five financial registers and reset payment timing. The calculator assumes each regular deposit is made at the end of its period, after that period earns interest. Store 3 periods, 5% per period, −1000 today, and −100 at the end of each period. Press `F`, then `×`, to solve for the final balance. Deposits are negative because they leave your pocket."),
      financial("Amortize one loan payment",
        [clearTVM, "2", storeN, "10", storeRate, "1000", storePV, "600±", storePayment, "1", op(7, "F")],
        at => String.raw`${at(6, "1000")}+\underbrace{${at(4, "100")}}_{\text{interest}}-\underbrace{${at(8, "600")}}_{\text{payment}}=${at(10, "500")}`,
        "X 500 remaining, Y 500 principal, Z 100 interest", "Clear TVM. Store a positive 1000 loan, 10% per period, and a −600 payment. Press `1`, then `F` and `5`, to analyze the first payment."),
      financial("Simple interest", [clearTVM, "3", storeN, "5", storeRate, "1000", storePV, op(12, "F")],
        at => String.raw`${at(6, "1000")}\times${at(4, "0.05")}\times${at(2, "3")}=${at(7, "150")}`,
        "150 interest", "Clear TVM, store 3 periods at 5% and a present value of 1000. `F`, then `2`, computes interest without compounding."),
      financial("Net present value and internal rate of return",
        [clearTVM, "1000±", op(8, "G"), "600", op(8, "G"), "660", op(8, "G"), "10", op(10, "G"), op(10, "F")],
        at => String.raw`${at(2, "-1000")}+\frac{${at(4, "600")}}{1.1}+\frac{${at(6, "660")}}{1.1^2}=${at(8, "90.91")}\qquad${at(9, "\\mathrm{IRR}\\approx16.60\\%")}`,
        "NPV ≈ 90.91 at 10%, then IRR ≈ 16.60%", "Press `G`, then `6`, after each cash flow. With 10 in X, `G`, then `−`, discounts the flows at 10% per period. `F`, then `−`, finds the rate at which NPV is zero."),
      financial("Straight-line and sum-of-years-digits depreciation",
        [clearTVM, depreciationInputs, op(11, "G"), depreciationInputs, op(11, "F")],
        at => String.raw`\frac{${at(1, "1000-100")}}{5}=${at(2, "180")}\qquad${at(3, "900")}\cdot\frac{5}{15}=${at(4, "300")}`,
        "Year-one depreciation 180 by SL, then 300 by SYD", "Enter cost, salvage value, life, and year. `G`, then `1`, spreads the cost evenly. Reenter those four values and press `F`, then `1`, to weight the first year more heavily."),
      financial("Double-declining-balance depreciation",
        [clearTVM, "200", storeRate, depreciationInputs, op(12, "G")],
        at => String.raw`${at(3, "1000")}\times\frac{${at(2, "2")}}{5}=${at(4, "400")}`,
        "X 400 depreciation, Y 500 remaining depreciable value", "Store 200 as the declining-balance factor in i%. Enter cost 1000, salvage 100, life 5, year 1. `G`, then `2`, applies the accelerated rate."),
      financial("Bond price and yield to maturity",
        [clearTVM, "5", storePayment, "5", storeRate, bondDates, op(13, "G"), storePV, bondDates, op(13, "F")],
        at => String.raw`${at(2, "\\text{Coupon }5\\%")}\quad${at(4, "\\text{Yield }5\\%")}\quad${at(6, "\\text{Price }100")}\quad${at(9, "\\text{Implied yield }5\\%")}`,
        "Clean price 100, then yield 5%", "Store 5 as both annual coupon and annual yield. Enter settlement 20260101 and maturity 20270101, then press `G` and `3` for price. Store that price as PV, reenter the dates, and press `F`, then `3`, to recover yield."),
      financial("Percent of a total", ["240E36", op(17, "G")],
        at => String.raw`\frac{${at(0, "36")}}{240}\times100=${at(1, "15\\%")}`,
        "15%", "Put the total in Y and the part in X. `G`, then `.`, calculates percent of total."),
      financial("Repeat a cash flow",
        [clearTVM, "1000±", op(8, "G"), "400E3", op(8, "F"), "0", op(10, "G")],
        at => String.raw`${at(2, "-1000")}+\underbrace{${at(4, "400+400+400")}}_{\text{three periods}}=${at(6, "200")}`,
        "NPV 200 at a 0% discount rate", "Append −1000 with `G` then `6`. Put 400 in Y and 3 in X, then press `F`, then `6`, to append three equal payments. Enter 0 and press `G`, then `−`, to find NPV."),
    ]},
  ];
})();

if (typeof module !== "undefined") module.exports = GUIDED_PRACTICE_GROUPS;
