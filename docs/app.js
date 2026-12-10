const { RPNCalculator, KEY_LABELS, EXPONENT_KEY, ANGLE_UNITS, ADVANCED_FUNCTION_BASE, DISPLAY_CELL_COUNT, CUSTOM_CONVERSION_BASE } = window.RetroRPN;

const KEYS = [
  { code: 0, title: "÷", f: "a", g: "", role: "normal" },
  { code: 1, title: "7", f: "b", g: "", role: "normal" },
  { code: 2, title: "8", f: "c", g: "", role: "normal" },
  { code: 3, title: "9", f: "d", g: "", role: "normal" },
  { code: 4, title: "g", f: "▶", g: "", role: "f" },
  { code: 5, title: "×", f: "yˣ", g: "√x", role: "normal" },
  { code: 6, title: "4", f: "eˣ", g: "ln", role: "normal" },
  { code: 7, title: "5", f: "10ˣ", g: "log", role: "normal" },
  { code: 8, title: "6", f: "1/x", g: "int", role: "normal" },
  { code: 9, title: "f", f: "●", g: "", role: "g" },
  { code: 10, title: "−", f: "ran", g: "|x|", role: "normal" },
  { code: 11, title: "1", f: "sin", g: "⁻¹", role: "normal", tight: true },
  { code: 12, title: "2", f: "cos", g: "⁻¹", role: "normal", tight: true },
  { code: 13, title: "3", f: "tan", g: "⁻¹", role: "normal", tight: true },
  { code: 14, title: "ENTER", f: "Cx", g: "⌫", role: "enter", anchor: "leading" },
  { code: 15, title: "+", f: "ST", g: "RC", role: "normal", anchor: "trailing" },
  { code: 16, title: "0", f: "e", g: "π", role: "normal" },
  { code: 17, title: "·", f: "over", g: "x↔y", role: "normal" },
  { code: 18, title: "+/−", f: "R↓", g: "R↑", role: "normal" },
];



const GROUPS = [
  {
    title: "Warm-up",
    problems: [
      {
        title: "Reciprocal",
        tex: String.raw`\htmlClass{at2}{\dfrac{\htmlClass{at2}{1}}{\htmlClass{at1}{4}}}`,
        answer: "0.25",
        keys: "4f6",
      },
      {
        title: "Reciprocal of a sum",
        tex: String.raw`\htmlClass{at6}{\dfrac{\htmlClass{at6}{1}}{\htmlClass{at2}{\dfrac{\htmlClass{at2}{1}}{\htmlClass{at1}{3}}}\htmlClass{at5}{+}\htmlClass{at4}{\dfrac{\htmlClass{at4}{1}}{\htmlClass{at3}{6}}}}}`,
        answer: "2",
        keys: "3f66f6+f6",
      },
      {
        title: "A chain",
        tex: String.raw`\htmlClass{at4}{(}\htmlClass{at1}{3}\htmlClass{at4}{\times}\htmlClass{at3}{4}\htmlClass{at4}{)}\htmlClass{at9}{+}\htmlClass{at8}{\dfrac{\htmlClass{at5}{8}}{\htmlClass{at7}{4}}}`,
        answer: "14",
        keys: "3E4×8E4÷+",
      },
    ],
  },
  {
    title: "Scientific notation",
    problems: [
      {
        title: "Enter an exponent with EEX",
        tex: String.raw`\htmlClass{at5}{\htmlClass{at2}{45}\times 10^{\htmlClass{at4}{3}}}`,
        answer: "45000",
        note: "Hold `ENTER` until EEX opens with a zero exponent. Enter the exponent and tap `ENTER` to finish. The display returns to ordinary notation when the result fits.",
        keys: "45e3E",
      },
      {
        title: "A billion",
        tex: String.raw`\begin{gathered}\htmlClass{at13}{\htmlClass{at7}{1000000}\times\htmlClass{at12}{1000}=1.0\times10^{9}}\quad\htmlClass{at18}{\htmlClass{at15}{10}^{\htmlClass{at17}{9}}=1.0\times10^{9}}\\[0.35em]\htmlClass{at21}{\htmlClass{at19}{1}\times10^{\htmlClass{at20}{9}}=1.0\times10^{9}}\end{gathered}`,
        answer: "1.0 × 10⁹, all three ways",
        note: "A billion does not fit in the eight-digit display. The display shows 1.0 with an exponent of 9. EEX means hold `ENTER`. Type `9`, then tap `ENTER`.",
        keys: "1000000E1000×10E9f×e9E",
      },
      {
        title: "A billionth",
        tex: String.raw`\begin{gathered}\htmlClass{at8}{\dfrac{\htmlClass{at1}{1}}{\htmlClass{at7}{\htmlClass{at4}{10}^{\htmlClass{at6}{9}}}}=1.0\times10^{-9}}\quad\htmlClass{at14}{\htmlClass{at10}{10}^{\htmlClass{at13}{-}\htmlClass{at12}{9}}=1.0\times10^{-9}}\\[0.35em]\htmlClass{at18}{\htmlClass{at15}{1}\times10^{\htmlClass{at17}{-}\htmlClass{at16}{9}}=1.0\times10^{-9}}\end{gathered}`,
        answer: "1.0 × 10⁻⁹, all three ways",
        note: "Too small for seven digits as well. The display shows 1.0 with an exponent of −9. EEX means hold `ENTER`. Type `9`, use `+/−` to make the exponent negative, then tap `ENTER`.",
        keys: "1E10E9f×÷10E9±f×e9±E",
      },
    ],
  },
  {
    title: "From the HP-35 handbook",
    problems: [
      {
        title: "1. Add, then multiply",
        tex: String.raw`\htmlClass{at6}{\htmlClass{at4}{(}\htmlClass{at1}{3}\htmlClass{at4}{+}\htmlClass{at3}{4}\htmlClass{at4}{)}\htmlClass{at6}{\times}\htmlClass{at5}{5}}`,
        answer: "35",
        keys: "3E4+5×",
      },
      {
        title: "2. Multiply, then add",
        tex: String.raw`\htmlClass{at7}{\htmlClass{at1}{3}\htmlClass{at7}{+}\htmlClass{at6}{(}\htmlClass{at3}{4}\htmlClass{at6}{\times}\htmlClass{at5}{5}\htmlClass{at6}{)}=23}\quad\htmlClass{at13}{\htmlClass{at11}{(}\htmlClass{at8}{4}\htmlClass{at11}{\times}\htmlClass{at10}{5}\htmlClass{at11}{)}\htmlClass{at13}{+}\htmlClass{at12}{3}=23}`,
        answer: "23, then 23",
        note: "Addition is symmetric, so the 3 can come before the product or after it.",
        keys: "3E4E5×+4E5×3+",
      },
      {
        title: "3. Three sums",
        tex: String.raw`\htmlClass{at4}{(}\htmlClass{at1}{3}\htmlClass{at4}{+}\htmlClass{at3}{4}\htmlClass{at4}{)}\htmlClass{at9}{\cdot}\htmlClass{at8}{(}\htmlClass{at5}{5}\htmlClass{at8}{+}\htmlClass{at7}{6}\htmlClass{at8}{)}\htmlClass{at14}{\cdot}\htmlClass{at13}{(}\htmlClass{at10}{7}\htmlClass{at13}{+}\htmlClass{at12}{8}\htmlClass{at13}{)}`,
        answer: "1,155",
        keys: "3E4+5E6+×7E8+×",
      },
      {
        title: "4. Two sums of quotients",
        featured: true,
        tex: String.raw`\htmlClass{at15}{\Biggl(}\htmlClass{at6}{\dfrac{\htmlClass{at1}{4}\htmlClass{at4}{\times}\htmlClass{at3}{5}}{\htmlClass{at5}{2}}}\htmlClass{at15}{+}\htmlClass{at14}{\dfrac{\htmlClass{at7}{2}\htmlClass{at8}{4}}{\htmlClass{at10}{3}\htmlClass{at13}{\times}\htmlClass{at12}{4}}}\htmlClass{at15}{\Biggr)}\htmlClass{at31}{\times}\htmlClass{at30}{\Biggl(}\htmlClass{at23}{\dfrac{\htmlClass{at16}{1}\htmlClass{at17}{8}}{\htmlClass{at19}{2}\htmlClass{at22}{+}\htmlClass{at21}{4}}}\htmlClass{at30}{+}\htmlClass{at29}{\dfrac{\htmlClass{at24}{2}\htmlClass{at27}{+}\htmlClass{at26}{6}}{\htmlClass{at28}{4}}}\htmlClass{at30}{\Biggr)}`,
        answer: "60",
        keys: "4E5×2÷24E3E4×÷+18E2E4+÷2E6+4÷+×",
      },
      {
        title: "5. Sine of π/6",
        tex: String.raw`\htmlClass{at4}{\sin}\htmlClass{at3}{\dfrac{\htmlClass{at1}{\pi}}{\htmlClass{at2}{6}}}`,
        answer: "0.499999",
        note: "Set Angles to Radians for this example.",
        keys: "g06÷f1",
      },
      {
        title: "6. A spherical angle",
        tex: String.raw`\htmlClass{at29}{\arccos\htmlClass{at28}{(\htmlClass{at11}{\htmlClass{at4}{\cos}\htmlClass{at3}{\dfrac{\htmlClass{at1}{\pi}}{\htmlClass{at2}{4}}}\htmlClass{at11}{\cdot}\htmlClass{at10}{\cos}\htmlClass{at9}{\dfrac{\htmlClass{at7}{\htmlClass{at5}{5}\htmlClass{at6}{\pi}}}{\htmlClass{at8}{6}}}}\htmlClass{at28}{+}\htmlClass{at22}{\htmlClass{at15}{\sin}\htmlClass{at14}{\dfrac{\htmlClass{at12}{\pi}}{\htmlClass{at13}{4}}}\htmlClass{at22}{\cdot}\htmlClass{at21}{\sin}\htmlClass{at20}{\dfrac{\htmlClass{at18}{\htmlClass{at16}{5}\htmlClass{at17}{\pi}}}{\htmlClass{at19}{6}}}}\htmlClass{at27}{\cdot}\htmlClass{at26}{\cos}\htmlClass{at25}{\dfrac{\htmlClass{at23}{\pi}}{\htmlClass{at24}{3}}})}}`,
        answer: "2.021496",
        note: "Set Angles to Radians for this example.",
        keys: "g04÷f25g0×6÷f2×g04÷f15g0×6÷f1×g03÷f2×+g2",
      },
      {
        title: "7a. A right triangle",
        tex: String.raw`\theta=\htmlClass{at3}{\dfrac{\htmlClass{at1}{\pi}}{\htmlClass{at2}{6}}},\ R=\htmlClass{at5}{5},\quad \htmlClass{at8}{x}=\htmlClass{at5}{R}\htmlClass{at8}{\htmlClass{at7}{\cos}\htmlClass{at6}{\theta}},\ \htmlClass{at12}{y}=\htmlClass{at8}{x}\htmlClass{at12}{\htmlClass{at11}{\tan}\htmlClass{at10}{\theta}}`,
        answer: "x = 4.330127, y = 2.5",
        note: "Set Angles to Radians for this example.",
        keys: "g06÷f+5g+f2×Eg+f3×f.",
      },
      {
        title: "7b. The same triangle, backwards",
        tex: String.raw`x=\htmlClass{at3}{4},\ y=\htmlClass{at1}{3},\quad \htmlClass{at5}{\theta}=\htmlClass{at5}{\arctan}\htmlClass{at4}{\dfrac{\htmlClass{at1}{3}}{\htmlClass{at3}{4}}},\ R=\htmlClass{at10}{\dfrac{\htmlClass{at8}{3}}{\htmlClass{at10}{\htmlClass{at7}{\sin}\htmlClass{at5}{\theta}}}}`,
        answer: "θ = 0.643501, R = 5",
        note: "Set Angles to Radians for this example.",
        keys: "3E4÷g3Ef13f.÷",
      },
      {
        title: "8. Five feet, three inches, in centimeters",
        tex: String.raw`\htmlClass{at12}{\left(\htmlClass{at7}{\htmlClass{at5}{\left(\htmlClass{at1}{5}\htmlClass{at5}{\times}\htmlClass{at3}{1}\htmlClass{at4}{2}\right)}\htmlClass{at7}{+}\htmlClass{at6}{3}}\right)\htmlClass{at12}{\times}\htmlClass{at8}{2}\htmlClass{at9}{.}\htmlClass{at10}{5}\htmlClass{at11}{4}\,\mathrm{cm}}`,
        answer: "160.02",
        keys: "5E12×3+2.54×",
      },
      {
        title: "9. Return after tax",
        tex: String.raw`\htmlClass{at30}{\dfrac{\htmlClass{at10}{(\htmlClass{at1}{2}\htmlClass{at2}{6}\htmlClass{at3}{7}\htmlClass{at4}{2}\htmlClass{at10}{-}\htmlClass{at6}{2}\htmlClass{at7}{3}\htmlClass{at8}{4}\htmlClass{at9}{1})}\htmlClass{at17}{\times}\htmlClass{at16}{(\htmlClass{at11}{1}\htmlClass{at16}{-}\htmlClass{at13}{0.}\htmlClass{at14}{3}\htmlClass{at15}{5})}\htmlClass{at20}{\times}\htmlClass{at18}{1}\htmlClass{at19}{2}}{\htmlClass{at21}{2}\htmlClass{at22}{3}\htmlClass{at23}{4}\htmlClass{at24}{1}\htmlClass{at29}{\times}\htmlClass{at26}{6}\htmlClass{at27}{.}\htmlClass{at28}{5}}}\htmlClass{at34}{\times}\htmlClass{at31}{1}\htmlClass{at32}{0}\htmlClass{at33}{0}`,
        answer: "16.9671",
        keys: "2672E2341-1E.35-×12×2341E6.5×÷100×",
      },
    ],
  },
  {
    title: "Memory",
    problems: [
      {
        title: "When the stack is full",
        tex: String.raw`\htmlClass{at41}{\htmlClass{at19}{\bigl(\htmlClass{at9}{(}\htmlClass{at1}{1}\htmlClass{at4}{+}\htmlClass{at3}{2}\htmlClass{at9}{)}\htmlClass{at9}{\times}\htmlClass{at8}{(}\htmlClass{at5}{3}\htmlClass{at8}{+}\htmlClass{at7}{4}\htmlClass{at8}{)}\htmlClass{at19}{+}\htmlClass{at18}{(}\htmlClass{at10}{5}\htmlClass{at13}{+}\htmlClass{at12}{6}\htmlClass{at18}{)}\htmlClass{at18}{\times}\htmlClass{at17}{(}\htmlClass{at14}{7}\htmlClass{at17}{+}\htmlClass{at16}{8}\htmlClass{at17}{)}\bigr)}\htmlClass{at41}{\times}\htmlClass{at39}{\bigl(\htmlClass{at29}{(}\htmlClass{at21}{2}\htmlClass{at24}{+}\htmlClass{at23}{3}\htmlClass{at29}{)}\htmlClass{at29}{\times}\htmlClass{at28}{(}\htmlClass{at25}{4}\htmlClass{at28}{+}\htmlClass{at27}{5}\htmlClass{at28}{)}\htmlClass{at39}{+}\htmlClass{at38}{(}\htmlClass{at30}{6}\htmlClass{at33}{+}\htmlClass{at32}{7}\htmlClass{at38}{)}\htmlClass{at38}{\times}\htmlClass{at37}{(}\htmlClass{at34}{8}\htmlClass{at37}{+}\htmlClass{at36}{9}\htmlClass{at37}{)}\bigr)}}`,
        answer: "49,476",
        keys: "1E2+3E4+×5E6+7E8+×+f+2E3+4E5+×6E7+8E9+×+g+×",
      },
    ],
  },
  {
    title: "Macros",
    problems: [
      {
        title: "Fahrenheit to Celsius",
        tex: String.raw`\htmlClass{at11}{\dfrac{\htmlClass{at7}{(\htmlClass{at3}{\htmlClass{at1}{2}\htmlClass{at2}{1}\htmlClass{at3}{2}}\htmlClass{at7}{-}\htmlClass{at6}{\htmlClass{at5}{3}\htmlClass{at6}{2}})}\htmlClass{at9}{\times}\htmlClass{at8}{5}}{\htmlClass{at10}{9}}=100}\quad\htmlClass{at16}{\htmlClass{at15}{\htmlClass{at13}{2}\htmlClass{at14}{1}\htmlClass{at15}{2}}=100}\quad\htmlClass{at19}{\htmlClass{at18}{\htmlClass{at17}{3}\htmlClass{at18}{2}}=0}\quad\htmlClass{at24}{\htmlClass{at23}{\htmlClass{at20}{7}\htmlClass{at21}{0}\htmlClass{at22}{.}\htmlClass{at23}{7}}=21.5}\quad\htmlClass{at29}{\htmlClass{at28}{\htmlClass{at25}{9}\htmlClass{at26}{8}\htmlClass{at27}{.}\htmlClass{at28}{6}}=37}`,
        answer: "100, 0, 21.5, 37",
        keys: "212g832-5×9÷g8212f832f870.7f898.6f8",
      },
      {
        title: "Celsius to Fahrenheit",
        tex: String.raw`\htmlClass{at11}{\htmlClass{at3}{\htmlClass{at1}{1}\htmlClass{at2}{0}\htmlClass{at3}{0}}\htmlClass{at6}{\times}\htmlClass{at8}{\dfrac{\htmlClass{at5}{9}}{\htmlClass{at7}{5}}}\htmlClass{at11}{+}\htmlClass{at10}{\htmlClass{at9}{3}\htmlClass{at10}{2}}=212}\quad\htmlClass{at16}{\htmlClass{at15}{\htmlClass{at13}{1}\htmlClass{at14}{0}\htmlClass{at15}{0}}=212}\quad\htmlClass{at18}{\htmlClass{at17}{0}=32}\quad\htmlClass{at23}{\htmlClass{at22}{\htmlClass{at19}{2}\htmlClass{at20}{1}\htmlClass{at21}{.}\htmlClass{at22}{5}}=70.7}\quad\htmlClass{at26}{\htmlClass{at25}{\htmlClass{at24}{3}\htmlClass{at25}{7}}=98.6}`,
        answer: "212, 32, 70.7, 98.6",
        keys: "100g89×5÷32+g8100f80f821.5f837f8",
      },
      {
        title: "A 15% tip",
        tex: String.raw`\htmlClass{at22}{\htmlClass{at4}{\htmlClass{at1}{4}\htmlClass{at2}{.}\htmlClass{at3}{8}\htmlClass{at4}{5}}\htmlClass{at10}{\times}\htmlClass{at8}{\htmlClass{at6}{.}\htmlClass{at7}{1}\htmlClass{at8}{5}}=0.73}\quad\htmlClass{at24}{5.58}\qquad\htmlClass{at30}{\htmlClass{at29}{\htmlClass{at25}{1}\htmlClass{at26}{4}\htmlClass{at27}{.}\htmlClass{at28}{7}\htmlClass{at29}{5}}=2.21}\quad\htmlClass{at31}{16.96}\qquad\htmlClass{at37}{\htmlClass{at36}{\htmlClass{at32}{2}\htmlClass{at33}{7}\htmlClass{at34}{.}\htmlClass{at35}{8}\htmlClass{at36}{5}}=4.18}\quad\htmlClass{at38}{32.03}\qquad\htmlClass{at44}{\htmlClass{at43}{\htmlClass{at39}{3}\htmlClass{at40}{6}\htmlClass{at41}{.}\htmlClass{at42}{7}\htmlClass{at43}{5}}=5.51}\quad\htmlClass{at45}{42.26}`,
        answer: "0.73, then 5.58; 2.21, then 16.96; 4.18, then 32.03; 5.51, then 42.26",
        keys: "4.85g÷.15g.×100×.5+g6100÷g÷+14.75f÷+27.85f÷+36.75f÷+",
      },
      {
        title: "Count to a million",
        tex: String.raw`\htmlClass{at3}{\htmlClass{at2}{1}+}\qquad\htmlClass{at13}{\htmlClass{at12}{\htmlClass{at6}{1}\htmlClass{at7}{0}\htmlClass{at8}{0}\htmlClass{at9}{0}\htmlClass{at10}{0}\htmlClass{at11}{0}\htmlClass{at12}{0}}\to 1000000}`,
        answer: "1000000",
        note: "It counts to a million on its own. Press any key to stop it.",
        keys: "g÷1+g÷fE1000000gf÷",
      },
      {
        title: "Roll a die",
        tex: String.raw`\htmlClass{at7}{\operatorname{int}(\htmlClass{at2}{\mathrm{ran}}\htmlClass{at4}{\times}\htmlClass{at3}{6}\htmlClass{at6}{+}\htmlClass{at5}{1})}\quad\htmlClass{at9}{1\text{–}6}\quad\htmlClass{at10}{1\text{–}6}\quad\htmlClass{at11}{1\text{–}6}\quad\htmlClass{at12}{1\text{–}6}\quad\htmlClass{at13}{1\text{–}6}\quad\htmlClass{at16}{c=\htmlClass{at15}{d}+}\quad\htmlClass{at22}{\htmlClass{at21}{\htmlClass{at19}{1}\htmlClass{at20}{0}\htmlClass{at21}{0}}\to 100\text{–}600}`,
        answer: "five rolls from 1 to 6, then a sum from 100 to 600",
        note: "C rolls the die and adds it. A hundred plays of C sums a hundred rolls.",
        keys: "g9f-6×1+g6g9f9f9f9f9f9g8f9+g8fE100gf8",
      },
      {
        title: "Track the average of dice rolls",
        tex: String.raw`\begin{gathered}\htmlClass{at8}{D=\htmlClass{at7}{\operatorname{int}(\htmlClass{at2}{\mathrm{ran}}\htmlClass{at4}{\times}\htmlClass{at3}{6}\htmlClass{at6}{+}\htmlClass{at5}{1})}}\\[0.35em]\text{Example: }\htmlClass{at12}{100}\text{ rolls},\quad\htmlClass{at16}{350}\text{ total},\quad\htmlClass{at19}{3.5}\text{ average}\\[0.35em]\htmlClass{at32}{C:\;\htmlClass{at23}{S\gets S+D},\quad\htmlClass{at27}{N\gets N+1},\quad\htmlClass{at31}{\bar{x}\gets S/N}}\\[0.35em]\htmlClass{at36}{0,0,0,0}\;\to\;\htmlClass{at37}{\infty}\;\htmlClass{at38}{\longrightarrow\text{ repeat }C}\end{gathered}`,
        answer: "a running average that tends toward 3.5",
        note: "Record a die roll in D. Use the example values to record C. Roll the old average out of X with `F`, then `+/−`, so the sum is in X. Add a roll to the sum, swap and add one to the count, then swap back. Use `Over` twice, swap, and divide to get the new average. Zero the stack, then use `1/x` to get infinity and repeat C. X shows the average, Y the sum, and Z the count. Press any calculator key or click Stop to end the run.",
        keys: "g9f-6×1+g6g9100E350E3.5g8f±f9+f.1+f.g.g.f.÷g80EEEf6gf8",
        continuous: true,
      },
      {
        title: "Iterated cosine",
        tex: String.raw`\htmlClass{at1}{1}\to\htmlClass{at3}{0.540302}\to\htmlClass{at5}{0.857553}\to\htmlClass{at6}{0.654289}\qquad\htmlClass{at9}{\htmlClass{at8}{\htmlClass{at7}{2}\htmlClass{at8}{9}}\to 0.739085}`,
        answer: "1, then 0.540302, then 0.857553, then 0.654289, then 0.739085",
        note: "Set Angles to Radians for this example.",
        keys: "f2g÷f2g÷f÷f÷29gf÷",
      },
      {
        title: "e to the minus x",
        tex: String.raw`\htmlClass{at2}{1}\to\htmlClass{at5}{0.367879}\to\htmlClass{at7}{0.6922}\to\htmlClass{at8}{0.500473}\qquad\htmlClass{at11}{\htmlClass{at10}{\htmlClass{at9}{2}\htmlClass{at10}{1}}\to 0.567143}`,
        answer: "1, then 0.367879, then 0.6922, then 0.500473, then 0.567143",
        keys: "±f4g÷±f4g÷f÷f÷21gf÷",
      },
      {
        title: "The golden ratio",
        tex: String.raw`\htmlClass{at5}{\htmlClass{at4}{\htmlClass{at3}{\htmlClass{at1}{1}\to 1,1}\to 1,1,1}\to 1,2}\to\htmlClass{at9}{3}\qquad\htmlClass{at15}{\htmlClass{at12}{\htmlClass{at11}{2}\htmlClass{at12}{0}}\to 1.618033\approx\varphi}`,
        answer: "1, 2, then 3, then 1.618033",
        keys: "1EEE+g÷f.g.+g÷20gf÷f.÷",
      },
      {
        title: "Square root by iteration",
        tex: String.raw`\htmlClass{at1}{1}\to\htmlClass{at9}{1.5}\to\htmlClass{at11}{1.416666}\to\htmlClass{at12}{1.414215}\to\htmlClass{at13}{1.414213\approx\sqrt{2}}`,
        answer: "1.5, then 1.416666, then 1.414215, then 1.414213",
        keys: "1g÷Ef62×+2÷g÷f÷f÷f÷",
      },
    ],
  },
  ...GUIDED_PRACTICE_GROUPS,
];

const ADVANCED_KEYS = new Map([
  [11, "sinh"], [12, "cosh"], [13, "tanh"], [3, "→R"],
  [5, "ˣ√y"], [6, "MOD"], [7, "logₓ y"], [8, "ROUND"],
  [0, "→DEG"], [1, "→RAD"], [2, "→P"], [10, "x!"],
  [15, "%"], [16, "φ"], [17, "DROP"], [18, "LAST X"],
]);
const FUNCTION_CATALOG = new Map(Object.values(KEYPAD_DATA.catalog).flat().map(entry => [entry[0], entry]));
const assignmentStorage = "retrorpn.keyAssignments";
const assignmentKey = (mode, code) => `${mode}.${code}`;
const defaultAssignments = (mode, code) => KEYPAD_DATA.layouts[mode]?.[code] ?? {};
const factoryLegend = (mode, code) => (mode === "Financial" ? KEYPAD_DATA.financialLegends[code] : null) ?? functionLegend(code);
const storedConversionBase = 10_000;
function conversionCode(id, reverse = false) {
  return (id < 100 ? 400 : storedConversionBase) + id * 2 + Number(reverse);
}
function conversionReference(code) {
  if (code >= 400 && code <= 437) return { key: Math.floor((code - 400) / 2), reverse: code % 2 === 1 };
  if (code >= storedConversionBase + 200) return { key: Math.floor((code - storedConversionBase) / 2), reverse: code % 2 === 1 };
  return null;
}
function conversionChoice(id, pending = {}) {
  return pending[id] ?? configuredConversions[id] ?? defaultConversionChoice(id);
}
function conversionRoute(code, pending = {}) {
  const angle = KEYPAD_DATA.angleConversions[code];
  if (angle) return { category: "Angles", from: angle[0], to: angle[1] };
  const reference = conversionReference(code);
  const choice = reference && conversionChoice(reference.key, pending);
  if (!choice?.from || !choice.to) return null;
  const [from, to] = conversionUnits(choice, reference.reverse);
  return { category: choice.category, from: from.short, to: to.short, fromName: from.name, toName: to.name };
}

function pairedRoutes(left, right) {
  return left && right && left.category === right.category &&
    ((left.from === right.to && left.to === right.from) ||
     (left.from === right.from && left.to === right.to));
}

function pairedConversion(assignments, pending = {}) {
  const left = conversionReference(assignments.G);
  const right = conversionReference(assignments.F);
  return pairedRoutes(conversionRoute(assignments.G, pending), conversionRoute(assignments.F, pending)) ||
    Boolean(left && right && left.key === right.key && left.reverse !== right.reverse);
}

function assignmentCommand(assignments, slot, pending = {}) {
  const code = assignments[slot];
  if (slot !== "G" && slot !== "F") return code;
  const left = conversionRoute(assignments.G, pending);
  const right = conversionRoute(assignments.F, pending);
  if (!pairedRoutes(left, right)) return code;
  if (left.category === "Currency") {
    const g = conversionReference(assignments.G);
    const f = conversionReference(assignments.F);
    const useF = conversionChoice(f.key, pending).manual === true && conversionChoice(g.key, pending).manual !== true;
    const shared = useF ? f : g;
    const opposite = (slot === "F") !== (useF && left.from !== right.from);
    return conversionCode(shared.key, shared.reverse !== opposite);
  }
  if (slot !== "F" || left.from !== right.from) return code;
  const reference = conversionReference(code);
  if (reference) return conversionCode(reference.key, !reference.reverse);
  return Number(Object.keys(KEYPAD_DATA.angleConversions).find(id => {
    const [from, to] = KEYPAD_DATA.angleConversions[id];
    return from === right.to && to === right.from;
  })) || code;
}

function tipAction(code, pending = {}) {
  if (code === 88 || code === 89) return { rate: 15, total: code === 89 };
  const reference = conversionReference(code);
  const choice = reference && conversionChoice(reference.key, pending);
  if (choice?.category === "Tip" && choice.rate != null) return { rate: choice.rate, total: reference.reverse };
  return null;
}

function keypadConversionUnits(mode, key, draft, pending = {}) {
  const units = new Map();
  const config = pageConfig(mode);
  const slots = ["Tap", "Hold", ...["G", "F", "H"].filter(slot => config[slot])];
  if (config.G && config.H) slots.push("GH");
  for (const spec of KEYS) {
    const shift = shiftForKey(spec.code);
    if (shift && !config[shift]) continue;
    const assignments = spec.code === key ? draft : keyAssignments[assignmentKey(mode, spec.code)] ??
      (mode === "Conversions" && CONVERSIONS.some(([code]) => code === spec.code) ?
        { G: conversionCode(spec.code), F: conversionCode(spec.code, true) } : defaultAssignments(mode, spec.code));
    for (const slot of slots) {
      const code = slot === "Hold" ? assignedHold(spec.code, null, assignments ?? {}) : assignments?.[slot];
      const tip = tipAction(code, pending);
      if (tip) {
        if (!units.has("Tip")) units.set("Tip", { rates: new Set() });
        units.get("Tip").rates.add(tip.rate);
      }
      const route = conversionRoute(code, pending);
      if (!route) continue;
      if (!units.has(route.category)) units.set(route.category, { units: new Set(), targets: new Set() });
      const context = units.get(route.category);
      context.units.add(route.from).add(route.to);
      context.targets.add(route.to);
    }
  }
  return units;
}

function routeLegend(route, context, paired) {
  const { category, from, to } = route;
  const units = context?.units ?? new Set();
  const reciprocal = units.size === 2 && context.targets.size === 2;
  if (category === "Currency") {
    const symbols = KEYPAD_DATA.currencySymbols;
    const unique = code => symbols[code] && [...units].every(other => other === code || symbols[other] !== symbols[code]);
    if (unique(from) && unique(to)) return paired ? symbols[to] : reciprocal ? `→${symbols[to]}` : `${symbols[from]}→${symbols[to]}`;
  }
  const angleLabels = { "°": "DEG", rad: "RAD", gon: "GRAD" };
  const label = unit => category === "Angles" ? angleLabels[unit] ?? unit : unit;
  if (paired) return label(to);
  if (reciprocal) return `→${label(to)}`;
  const source = category === "Angles" && angleLabels[from] ? angleLabels[from][0] : label(from);
  return `${source}→${label(to)}`;
}

function functionLegend(code, assignments, pending = {}, slot, pageUnits, showTipRate = false) {
  const command = slot ? assignmentCommand(assignments, slot, pending) : code;
  const tip = tipAction(command, pending);
  if (tip) {
    const label = tip.total ? "Tot" : "Tip";
    return showTipRate || (pageUnits?.get("Tip")?.rates.size ?? 0) > 1 ? `${label} ${tip.rate}%` : label;
  }
  const route = conversionRoute(command, pending);
  if (route) {
    const paired = (slot === "G" || slot === "F") && pairedConversion(assignments, pending);
    return routeLegend(route, pageUnits?.get(route.category), paired);
  }
  if (stackXOnTop && (command === 218 || command === 238)) return command === 218 ? "R↑" : "R↓";
  const reference = conversionReference(command);
  if (!reference) return FUNCTION_CATALOG.get(command)?.[1] ?? "";
  const config = conversionChoice(reference.key, pending);
  if (!config) return "Conv";
  if ((slot === "G" || slot === "F") && pairedConversion(assignments, pending)) {
    return conversionLabels(config)[Number(reference.reverse)];
  }
  return directionalConversionLabel(config, reference.reverse);
}
const macroLetter = index => String.fromCharCode(97 + index);
const editableKey = code => code !== 4 && code !== 9 && code !== H_KEY;
let keyAssignments = {};
try {
  const saved = localStorage.getItem(assignmentStorage);
  if (saved) keyAssignments = JSON.parse(saved) ?? {};
  else {
    const previous = JSON.parse(localStorage.getItem("retrorpn.multiplyAssignments"));
    if (previous) keyAssignments["Advanced.5"] = previous;
  }
} catch {}


const CONVERSION_OPCODES = [
  [5, "°C", "°F"], [6, "m", "ft"], [7, "cm", "in"],
  [8, "km", "mi"], [10, "Tip", "Tot"], [11, "kg", "lb"],
  [12, "€", "$"], [13, "¥", "$"], [16, "mL", "cup"],
];
const TIP_KEY = 10;
const CUPS_KEY = 7;
const PERCENT_KEY = 16;
const CUP_OPCODE_INDEX = CONVERSION_OPCODES.length - 1;
const CONVERSIONS = CONVERSION_OPCODES.slice(0, -1).map(entry =>
  entry[0] === CUPS_KEY ? [CUPS_KEY, "mL", "cup"] : entry);
const CONVERSION_BASE = ADVANCED_FUNCTION_BASE + 39;
// Indexed by operation code so recorded macros keep their meaning when labels move.
const ADVANCED_CODES = [11, 12, 13, 10, 5, 6, 7, 8, 4, 0, 1, 6, 15, 16, 4, 18, 8, 11, 12, 13, 17, 16, 14, 7, 15, 18, 15, 10, 2, 3, 4, 5, 2, 3, 4, null, null, 15, 15, ...CONVERSION_OPCODES.flatMap(([code]) => Array(2).fill(code === PERCENT_KEY ? CUPS_KEY : code))];
const INVERSE_HYPERBOLIC_BASE = ADVANCED_FUNCTION_BASE + 17;
const INVERSE_HYPERBOLIC = ["asinh", "acosh", "atanh"];
const PERCENT_CHANGE_KEY = ADVANCED_FUNCTION_BASE + 26;
const GAMMA_KEY = ADVANCED_FUNCTION_BASE + 27;
const FIX_KEY = ADVANCED_FUNCTION_BASE + 35;
const AUTO_FORMAT_KEY = ADVANCED_FUNCTION_BASE + 36;
const NUMBERED_STORE_KEY = ADVANCED_FUNCTION_BASE + 37;
const NUMBERED_RECALL_KEY = ADVANCED_FUNCTION_BASE + 38;
const H_KEY = ADVANCED_FUNCTION_BASE + ADVANCED_CODES.length;
const H_SPEC = { code: H_KEY, title: "h", f: "", g: "", role: "h" };
for (const [key, assignments] of Object.entries(keyAssignments)) {
  if (key === assignmentKey("Advanced", H_KEY)) delete keyAssignments[key];
  else if (key.startsWith("Advanced.") && Object.hasOwn(assignments, "FH")) {
    assignments.GH = assignments.FH;
    delete assignments.FH;
  }
}



const GRID = {
  0: [1, 1], 1: [2, 1], 2: [3, 1], 3: [4, 1], 4: [5, 1],
  5: [1, 2], 6: [2, 2], 7: [3, 2], 8: [4, 2], 9: [5, 2],
  10: [1, 3], 11: [2, 3], 12: [3, 3], 13: [4, 3], 14: [5, 3],
  15: [1, 4], 16: [2, 4], 17: [3, 4], 18: [4, 4],
};

const configurationBridge = window.webkit?.messageHandlers?.retrorpnConfiguration;
let lastSyncedConfiguration = "";
let configurationScheduled = false;
let incomingConfiguration = {};

let liveMirrorEnabled = false;
let liveMirrorFrame = null;
let mirrorDisplayExpanded = false;
const offlineBaselineKey = "retrorpn.offlineCalculation";
let offlineBaseline = null;
if (configurationBridge) {
  try {
    const saved = localStorage.getItem(offlineBaselineKey);
    offlineBaseline = migrateOfflineBaseline(saved);
    if (offlineBaseline !== saved) saveOfflineBaseline(offlineBaseline);
  } catch {}
}
let offlineWatchFrame = null;
let calculationConflict = false;
let pendingCalculationCopy = null;
const isUsingLiveCalculator = () => liveMirrorEnabled && !offlineBaseline;
const displayExpanded = () => isUsingLiveCalculator() ? mirrorDisplayExpanded : calc.model.fullscreen;
let pendingMirrorFrame = null;
let mirrorRender = 0;
let mirrorInputSequence = 0;
let mirrorPredictionReady = false;
let pendingMirrorInputs = [];
let lastLiveFrameAt = 0;
let lastLiveProbeAt = 0;
let liveStatusSent = "";
let liveSyncDetail = "";

function publishLiveSyncStatus(status) {
  if (status !== "different") liveSyncDetail = "";
  const sent = status + "\n" + liveSyncDetail;
  if (!configurationBridge || liveStatusSent === sent) return;
  liveStatusSent = status + "\n" + liveSyncDetail;
  configurationBridge.postMessage({
    _calculationSyncStatus: status,
    _calculationSyncDetail: liveSyncDetail
  });
}

if (configurationBridge) {
  setInterval(() => {
    if (!liveMirrorEnabled || document.hidden) return;
    const now = Date.now();
    const waitingSince = pendingMirrorInputs[0]?.sentAt;
    const stalled = waitingSince ? now - waitingSince >= 2500 : now - lastLiveFrameAt >= 6500;
    if (stalled && !calculationConflict) publishLiveSyncStatus("stalled");
    if (now - lastLiveProbeAt >= 4000 || stalled && now - lastLiveProbeAt >= 1500) {
      lastLiveProbeAt = now;
      configurationBridge.postMessage({ _refreshLiveCalculation: "true" });
      if (!calculationConflict && !offlineBaseline && pendingMirrorInputs.length) transmitMirrorInputs();
    }
  }, 750);
}
const mirrorShift = { armed: false, withG: false };
let keypadBeforeMirror = null;
let resumingLiveCalculator = false;
const mirrorCalculator = new RPNCalculator();
mirrorCalculator.onUpdate = () => {
  if (liveMirrorFrame && !replayingMirrorInputs) paintLiveCalculation();
};
let replayingMirrorInputs = false;
const visibleCalculator = () => isUsingLiveCalculator() && liveMirrorFrame ? mirrorCalculator : calc;
const calc = new RPNCalculator();
const CALCULATOR_STATE_KEY = "retrorpn.state";
let restoredSyncState = null;
let liveCheckpointTimer = null;
try {
  const snapshot = JSON.parse(localStorage.getItem(CALCULATOR_STATE_KEY), (_, value) => {
    return ["Infinity", "-Infinity", "NaN"].includes(value?.nonFinite) ? Number(value.nonFinite) : value;
  });
  if (snapshot && typeof snapshot.display === "string" &&
      [4, 26].includes(snapshot.programs?.length) && snapshot.programs.every(Array.isArray) &&
      [snapshot.x, snapshot.y, snapshot.z, snapshot.t, snapshot.stored].every(
        value => typeof value === "number")) {
    const { syncCheckpoint, ...model } = snapshot;
    calc.restore(model);
    if (configurationBridge && syncCheckpoint) {
      restoredSyncState = syncCheckpoint;
      offlineBaseline = migrateOfflineBaseline(syncCheckpoint.baseline);
    }
  }
} catch (error) { /* Start fresh if storage is unavailable or invalid. */ }
let personalSnapshot = calc.model;

function saveCalculatorState() {
  clearTimeout(liveCheckpointTimer);
  liveCheckpointTimer = null;
  try {
    const usingMirror = liveMirrorEnabled && liveMirrorFrame && !offlineBaseline;
    const model = usingMirror ? { ...mirrorCalculator.model, fullscreen: mirrorDisplayExpanded } : personalSnapshot;
    const syncCheckpoint = configurationBridge ? {
      baseline: usingMirror ? calculationSignature(liveMirrorFrame) : offlineBaseline,
      keypad: keypadMode,
      hArmed: usingMirror ? mirrorShift.armed : hArmed,
      hWithG: usingMirror ? mirrorShift.withG : hWithG
    } : undefined;
    localStorage.setItem(CALCULATOR_STATE_KEY, JSON.stringify({ ...model, syncCheckpoint }, (_, value) =>
      typeof value === "number" && !Number.isFinite(value) ? { nonFinite: String(value) } : value));
  } catch (error) { /* The calculator still works without storage. */ }
}

function scheduleLiveCheckpoint() {
  if (liveCheckpointTimer === null) liveCheckpointTimer = setTimeout(saveCalculatorState, 120);
}

window.addEventListener("pagehide", saveCalculatorState);
document.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "hidden") saveCalculatorState();
});
calc.onUpdate = () => render();
const RECORD_MARK_RADIUS = 4.35;
let buttons;
const held = new Set();
let flashed = null;
let flashTimer = 0;
const stopwatchStorage = "retrorpn.stopwatchUnlocked";
let stopwatchUnlocked = false;
try { stopwatchUnlocked = localStorage.getItem(stopwatchStorage) === "1"; } catch {}
function unlockStopwatch() {
  stopwatchUnlocked = true;
  try { localStorage.setItem(stopwatchStorage, "1"); } catch {}
}

let stopwatchStarted = null;
let stopwatchElapsed = null;
let stopwatchFrame = 0;
let displayPress = null;
let showsPortrait = false;
let showsOutpost = false;
let showsSettings = false;
let showingSomeone = false;
window.setRetroRPNAudience = function (showing) {
  showingSomeone = showing;
  censorAudience();
};
let expandedPane = "main";
let leftHanded = false;
let shiftLabels = false;
const factoryKeypadModes = ["Conversions", "Classic", "Advanced", "Financial"];
const KEYPAD_MODES = [...factoryKeypadModes];
const keypadModeStorage = "retrorpn.keypadMode";
const pageStorage = "retrorpn.keypadPages";
const defaultPage = mode => ({ mode, G: true, F: true, H: mode === "Advanced" });
let pageConfigs = KEYPAD_MODES.map(defaultPage);
let keypadMode = "Classic";
try {
  const pages = JSON.parse(localStorage.getItem(pageStorage));
  if (Array.isArray(pages) && pages.length && pages.every(page => typeof page?.mode === "string")) {
    pageConfigs = pages;
    KEYPAD_MODES.splice(0, KEYPAD_MODES.length, ...pages.map(page => page.mode));
  }
  const saved = restoredSyncState?.keypad ?? localStorage.getItem(keypadModeStorage);
  keypadMode = KEYPAD_MODES.includes(saved) ? saved : KEYPAD_MODES.includes("Classic") ? "Classic" : KEYPAD_MODES[0];
} catch {}
const pageConfig = mode => pageConfigs.find(page => page.mode === mode) ?? defaultPage(mode);
const hasH = mode => pageConfig(mode).H;
const shiftCount = mode => ["G", "F", "H"].filter(shift => pageConfig(mode)[shift]).length;
// Three function keys need the short keys and the legends above them.
// Two, one, or none use the classic row heights, with legends on the key faces.
const compactRail = mode => shiftCount(mode) >= 3;
const isAdvanced = () => hasH(keypadMode);
const pageTitle = mode => mode.startsWith("custom-") ? "Custom" : mode;
const shiftForKey = code => ({4: "G", 9: "F", [H_KEY]: "H"})[code];
let hArmed = restoredSyncState?.hArmed === true;
let hWithG = restoredSyncState?.hWithG === true;
let usesLed = true;
const CONTRAST_LEVELS = ["Low", "Medium", "High"];
let displayContrast = "Medium";
// False draws the manual's stack, with X at the bottom. True puts X on top.
let stackXOnTop = false;
try {
  const savedAngleUnit = localStorage.getItem("retrorpn.angleUnit");
  calc.angleUnit = Object.hasOwn(ANGLE_UNITS, savedAngleUnit) ? savedAngleUnit
    : savedAngleUnit === null && localStorage.getItem("retrorpn.usesDegrees") === "1" ? "Degrees" : "Radians";
  leftHanded = localStorage.getItem("retrorpn.leftHanded") === "1";
  shiftLabels = localStorage.getItem("retrorpn.shiftLabels") === "1";
  usesLed = localStorage.getItem("retrorpn.usesLed") !== "0";
  const savedContrast = localStorage.getItem("retrorpn.contrast");
  if (CONTRAST_LEVELS.includes(savedContrast)) displayContrast = savedContrast;
  stackXOnTop = localStorage.getItem("retrorpn.stackXOnTop") === "1";
} catch (error) {
  stackXOnTop = false;
}

const watch = document.getElementById("watch");
const face = document.createElement("div");
face.className = "face";
const lcd = document.createElement("div");
lcd.className = "lcd";
lcd.setAttribute("role", "button");
lcd.tabIndex = 0;
lcd.setAttribute("aria-label", "display, show the stack");
const keypadPager = document.createElement("div");
keypadPager.className = "keypad-pager";
const keypadViewport = document.createElement("div");
keypadViewport.className = "keypad-viewport";
const keypadTrack = document.createElement("div");
keypadTrack.className = "keypad-track";
keypadViewport.append(keypadTrack);
const keypadIndicators = document.createElement("div");
keypadIndicators.className = "keypad-indicators";
keypadIndicators.setAttribute("role", "group");
keypadIndicators.setAttribute("aria-label", "Keypad page");
function createKeypadPage(mode) {
  const element = document.createElement("div");
  element.className = "keypad " + (compactRail(mode) ? "advanced" : mode === "Conversions" ? "conversions" : "classic");
  element.classList.toggle("financial", mode === "Financial");
  element.classList.toggle("has-h", hasH(mode));
  element.dataset.mode = mode;
  element.setAttribute("aria-label", pageTitle(mode) + " keypad");
  const grid = document.createElement("div");
  grid.className = "key-grid";
  const gridViewport = document.createElement("div");
  gridViewport.className = "key-grid-viewport";
  gridViewport.append(grid);
  element.append(gridViewport);
  keypadTrack.append(element);
  const indicator = document.createElement("span");
  indicator.setAttribute("aria-hidden", "true");
  keypadIndicators.append(indicator);
  return { element, grid, mode, indicator, buttons: {} };
}
const keypadPages = KEYPAD_MODES.map(createKeypadPage);
buttons = keypadPages.find(page => page.mode === keypadMode).buttons;
keypadPager.append(keypadViewport, keypadIndicators);
face.append(lcd, keypadPager);
watch.append(face);

// Use ordinary glyphs at a shared size instead of font-dependent Unicode superscripts.
function setKeyLegend(node, label) {
  node.classList.toggle("tip-rate", /^(Tip|Tot) .+%$/.test(label));
  let base = label;
  let mark = "";
  let trailing = "";
  const lowered = label === "logₓ y";
  if (lowered) {
    base = "log";
    mark = "x";
    trailing = " y";
  } else if (label === "ˣ√y") {
    base = "";
    mark = "x";
    trailing = "√y";
  } else if (label === "⁻¹") {
    base = "";
    mark = "−1";
  } else if (label.endsWith("ˣ") || label === "x²") {
    base = label.slice(0, -1);
    mark = label === "x²" ? "2" : "x";
  }
  node.textContent = base;
  if (mark) {
    const script = document.createElement(lowered ? "sub" : "sup");
    script.className = lowered ? "key-script key-subscript" : "key-script";
    script.textContent = mark;
    node.append(script, trailing);
  }
}

function appendFaceHLegends(legend, mode, code, assignments, pageUnits) {
  const config = pageConfig(mode);
  if (!config.H || compactRail(mode)) return;
  const numeric = Number(code);
  if (numeric === H_KEY) {
    if (!config.F) return;
    const label = functionLegend(assignments.F, assignments, {}, "F", pageUnits);
    if (!label) return;
    const tag = document.createElement("span");
    tag.className = "g-lab";
    setKeyLegend(tag, label);
    legend.append(tag);
    return;
  }
  if (!editableKey(numeric) && numeric !== 14) return;
  const inverse = [41, 42, 43].includes(assignments.H) && assignments.GH === assignments.H + 17;
  const percent = assignments.H === 65 && assignments.GH === 67;
  for (const slot of percent ? ["GH", "H"] : ["H", "GH"]) {
    if (slot === "GH" ? !config.G : numeric === 14) continue;
    const command = assignments[slot];
    if (command == null) continue;
    const label = functionLegend(command, assignments, {}, slot, pageUnits);
    if (!label) continue;
    const tag = document.createElement("span");
    tag.className = slot === "GH" ? "dual-shift-cue" : "h-lab";
    const caption = slot === "GH" && inverse ? "⁻¹" : slot === "GH" && percent ? "Δ" : label;
    setKeyLegend(tag, [215, 235].includes(command) ? "·" + caption : caption);
    legend.append(tag);
  }
}

function keypadRailIndex(mode, code) {
  if (![H_KEY, 4, 9, 14].includes(code)) return undefined;
  const config = pageConfig(mode);
  return [H_KEY, 4, 9].filter(key => config[shiftForKey(key)]).concat(14).indexOf(code);
}

function addKey(page, spec) {
  const { element: keypad, grid: keyGrid } = page;
  const button = document.createElement("button");
  button.type = "button";
  button.dataset.keyCode = spec.code;
  button.className = "key" + (spec.role === "f" || spec.role === "g" ? " shift" : "") + (spec.code === 18 ? " sign" : "");
  if (spec.role === "f") button.classList.add("f");
  if (spec.role === "g") button.classList.add("g");
  if (spec.role === "h") button.classList.add("shift", "h");
  if (spec.role === "enter") button.classList.add("enter");
  if (spec.code >= 14 && spec.code <= 18) button.classList.add("bottom-row");
  if (spec.conversion) {
    button.classList.add("conversion-key");
    button.classList.toggle("tip-conversion", spec.f === "Tip" && spec.g === "Tot");
  }
  const macro = defaultAssignments(page.mode, spec.code).Macro != null;
  button.classList.toggle("macro-key", macro);
  const [column, row] = GRID[spec.code] || [5, 1];
  const railIndex = keypadRailIndex(page.mode, spec.code);
  if (railIndex !== undefined) {
    button.classList.add("key-rail");
    button.style.setProperty("--rail-index", railIndex);
  }
  button.style.setProperty("--right-column", column);
  button.style.setProperty("--left-column", column === 1 || column === 5 ? 6 - column : column);
  button.style.setProperty("--key-row", railIndex === undefined ? row
    : spec.role === "enter" ? `${railIndex + 1} / -1` : railIndex + 1);
  button.setAttribute("aria-label", labelFor(spec, pageConfig(page.mode)));
  const inner = document.createElement("span");
  inner.className = "key-face";
  const current = keyAssignments[assignmentKey(page.mode, spec.code)] ?? defaultAssignments(page.mode, spec.code);
  const hold = editableKey(spec.code) ? assignedHold(spec.code, null, current) : null;
  const holdLabel = functionLegend(hold);
  if (spec.role === "enter") {
    const word = document.createElement("span");
    word.className = "enter-word";
    for (const character of "ENTER") {
      const line = document.createElement("span");
      line.textContent = character;
      word.append(line);
    }
    const exponentLegend = document.createElement("span");
    exponentLegend.className = "enter-exponent";
    exponentLegend.textContent = holdLabel;
    exponentLegend.hidden = !holdLabel;
    exponentLegend.setAttribute("aria-hidden", "true");
    const compactWord = document.createElement("span");
    compactWord.className = "enter-horizontal";
    compactWord.textContent = "ENTER";
    compactWord.setAttribute("aria-hidden", "true");
    const clearLegend = document.createElement("span");
    clearLegend.className = "enter-clear";
    clearLegend.hidden = true;
    clearLegend.setAttribute("aria-hidden", "true");
    inner.append(word, compactWord, exponentLegend, clearLegend);
  } else {
    const title = document.createElement("span");
    title.className = "title";
    title.textContent = spec.title;
    inner.append(title);
    if (holdLabel) {
      const cue = document.createElement("span");
      cue.className = "plain-hold-legend";
      button.classList.add("has-plain-hold");
      cue.textContent = holdLabel;
      cue.setAttribute("aria-hidden", "true");
      inner.append(cue);
    }
  }
  const legend = document.createElement("span");
  legend.className = "legend" + (spec.anchor ? " " + spec.anchor : "") + (spec.tight ? " tight" : "") + (spec.code === 17 ? " swap" : "");
  const config = pageConfig(page.mode);
  if (spec.role === "f") {
    legend.append(cuePair(config.F ? [playTriangle(), iterateMark()] : [playTriangle()]));
  } else if (spec.role === "g") {
    legend.append(cuePair(config.G ? [recordDot(), stopSquare()] : [recordDot()]));
  } else {
    if (spec.f) {
      const fLab = document.createElement("span");
      fLab.className = "f-lab" + (macro ? " program" : "");
      setKeyLegend(fLab, spec.f);
      if (spec.f === "ST" && assignedHold(spec.code, "G", current) === NUMBERED_STORE_KEY) {
        const holdDot = document.createElement("span");
        holdDot.className = "numbered-memory-dot";
        holdDot.setAttribute("aria-hidden", "true");
        legend.append(holdDot);
      }
      legend.append(fLab);
    }
    if (spec.g) {
      if (spec.f !== "ST" && spec.g === "RC" && assignedHold(spec.code, "F", current) === NUMBERED_RECALL_KEY) {
        const holdDot = document.createElement("span");
        holdDot.className = "numbered-memory-dot";
        holdDot.setAttribute("aria-hidden", "true");
        legend.append(holdDot);
      }
      const gLab = document.createElement("span");
      gLab.className = "g-lab";
      setKeyLegend(gLab, spec.g);
      legend.append(gLab);
    }
  }
  appendFaceHLegends(legend, page.mode, spec.code, current, keypadConversionUnits(page.mode));
  inner.append(legend);
  button.append(inner);
  button.addEventListener("click", (event) => {
    // A touch release that closes the display can expose a key under the finger.
    if (event.detail === 0 && !event.pointerType && page.mode === keypadMode) userPress(spec.code);
  });
  (railIndex === undefined ? keyGrid : keypad).append(button);
  page.buttons[spec.code] = button;
  const shift = shiftForKey(spec.code);
  if (shift && !pageConfig(page.mode)[shift]) {
    button.style.display = "none";
    button.disabled = true;
  }
  button.addEventListener("contextmenu", event => {
    event.preventDefault();
    if (!keypadPointer && !calc.model.awaitingFixDigit && !RetroRPN.awaitingNumberedRegister(calc.model)) openAssignmentEditor(page.mode, spec.code);
  });
  if (spec.role === "h" || ADVANCED_KEYS.has(spec.code)) {
    const band = document.createElement("span");
    band.className = "advanced-legend";
    if (spec.code === 5 || spec.code === 16) band.classList.add("raised-legend");
    const caption = document.createElement("span");
    caption.className = "number-page-h";
    if (spec.role === "h") band.classList.add("fix-legend");
    setKeyLegend(caption, functionLegend(defaultAssignments(page.mode, spec.code)[spec.role === "h" ? "F" : "H"]));
    if (spec.role === "h" && !pageConfig(page.mode).F) caption.hidden = true;
    const dual = defaultAssignments(page.mode, spec.code).GH;
    const fused = spec.code === 15 || (spec.code >= 11 && spec.code <= 13);
    band.classList.toggle("split-upper-legend", dual != null && !fused);
    band.append(caption);
    if (dual != null && pageConfig(page.mode).G) {
      const cue = document.createElement("span");
      cue.className = spec.code === 15 ? "percent-change-cue" : "dual-shift-cue";
      setKeyLegend(cue, spec.code === 15 ? "Δ" : (spec.code >= 11 && spec.code <= 13) ? "⁻¹" : functionLegend(dual));
      if (fused) {
        if (spec.code === 15) caption.prepend(cue);
        else caption.append(cue);
      } else {
        band.append(cue);
      }
    }
    band.setAttribute("aria-hidden", "true");
    band.style.setProperty("--right-column", column);
    band.style.setProperty("--left-column", column === 1 || column === 5 ? 6 - column : column);
    band.style.setProperty("--legend-row", railIndex ?? row - 1);
    band.dataset.keyCode = spec.code;
    (railIndex === undefined ? keyGrid : keypad).append(band);
  }
}
let configuredConversions = {};
try { configuredConversions = JSON.parse(localStorage.getItem("retrorpn.conversionKeys")) || {}; } catch {}

function saveConversions() {
  scheduleCompanionConfiguration();
  try { localStorage.setItem(conversionStorage, JSON.stringify(configuredConversions)); } catch {}
}

if (!configuredConversions[CUPS_KEY] && configuredConversions[PERCENT_KEY]) {
  configuredConversions[CUPS_KEY] = configuredConversions[PERCENT_KEY];
  delete configuredConversions[PERCENT_KEY];
  saveConversions();
}

function updateConversionLegend(code) {
  updateAssignmentLegends();
  if (!CONVERSIONS.some(([key]) => key === code)) {
    updateWrapCopies();
    return;
  }
  if (keyAssignments[assignmentKey("Conversions", code)]) {
    updateWrapCopies();
    return;
  }
  const config = configuredConversions[code];
  const button = keypadPages.find(page => page.mode === "Conversions")?.buttons[code];
  if (!button || !button.querySelector(".f-lab") || !button.querySelector(".g-lab")) return;
  button.classList.toggle("tip-conversion", (config ?? defaultConversionChoice(code))?.category === "Tip");
  const labels = [".f-lab", ".g-lab"].map(selector => button.querySelector(selector).textContent);
  button.setAttribute("aria-label", `${(code === H_KEY ? "H" : KEYS.find(key => key.code === code).title)}, G ${labels[0]}, F ${labels[1]}. Hold to edit conversion.`);
  updateWrapCopies();
}

function saveKeyAssignments(pending = {}) {
  scheduleCompanionConfiguration();
  Object.assign(configuredConversions, pending);
  const used = new Set(Object.values(keyAssignments).flatMap(assignments =>
    Object.entries(assignments).filter(([slot]) => slot !== "Macro").map(([, code]) => conversionReference(code)?.key)));
  for (const id of Object.keys(configuredConversions).map(Number)) {
    if (id >= 100 && !used.has(id)) delete configuredConversions[id];
  }
  saveConversions();
  try { localStorage.setItem(assignmentStorage, JSON.stringify(keyAssignments)); } catch {}
}

function populateKeypadPage(page) {
  for (const spec of hasH(page.mode) ? [...KEYS, H_SPEC] : KEYS) {
    const conversion = page.mode === "Conversions" && CONVERSIONS.find(([code]) => code === spec.code);
    const pair = conversion && { G: conversionCode(spec.code), F: conversionCode(spec.code, true) };
    const labels = pair && conversion.slice(1);
    const factory = defaultAssignments(page.mode, spec.code);
    const config = pageConfig(page.mode);
    if (factory.G === 67 && factory.F === 65 && config.G && config.F) {
      addKey(page, { ...spec, f: "Δ", g: "%", tight: true });
      page.buttons[spec.code].setAttribute("aria-label", "zero, g percent change, f percent");
      continue;
    }
    const glyphs = editableKey(spec.code) && spec.role !== "h" ? {
      ...spec, f: factory.Macro == null ? factoryLegend(page.mode, factory.G) : macroLetter(factory.Macro),
      g: spec.tight && factory.F === factory.G + 20 ? "⁻¹" : factoryLegend(page.mode, factory.F),
      tight: spec.tight && (factory.F === factory.G + 20 || (factory.G === 67 && factory.F === 65))
    } : spec;
    const painted = labels ? { ...spec, f: labels[0], g: labels[1], tight: false, conversion: true } : glyphs;
    if (editableKey(spec.code)) {
      if (!config.G && factory.Macro == null) painted.f = "";
      if (!config.F) painted.g = "";
      if (!config.G && painted.g === "⁻¹") { painted.g = functionLegend(factory.F); painted.tight = false; }
      if (!config.G && !config.F) painted.f = "";
    }
    addKey(page, painted);
  }
}

for (const page of keypadPages) populateKeypadPage(page);

function updateAssignmentLegends() {
  for (const page of keypadPages) {
    const pageUnits = keypadConversionUnits(page.mode);
    for (const [code, key] of Object.entries(page.buttons)) {
      const custom = keyAssignments[assignmentKey(page.mode, code)];
      const config = pageConfig(page.mode);
      const enterH = key.querySelector(".enter-clear");
      if (enterH) {
        const current = custom ?? defaultAssignments(page.mode, Number(code));
        const label = config.H ? functionLegend(current.H, current, {}, "H", pageUnits) : "";
        setKeyLegend(enterH, label);
        enterH.hidden = !label;
      }
      const holdLegend = key.querySelector(".plain-hold-legend, .enter-exponent");
      if (holdLegend && custom) {
        holdLegend.textContent = functionLegend(assignedHold(Number(code), null, custom), undefined, {}, undefined, pageUnits);
      }
      if (!custom) {
        if (page.mode === "Conversions" && CONVERSIONS.some(([id]) => id === Number(code))) {
          const pair = { G: conversionCode(Number(code)), F: conversionCode(Number(code), true) };
          const captions = [];
          for (const [slot, css] of [["G", ".f-lab"], ["F", ".g-lab"]]) {
            if (!config[slot]) continue;
            const caption = functionLegend(pair[slot], pair, {}, slot, pageUnits);
            const label = key.querySelector(css);
            if (label) setKeyLegend(label, caption);
            if (caption) captions.push(`${slot} ${caption}`);
          }
          const title = key.querySelector(".title")?.textContent;
          key.setAttribute("aria-label", `${[title, ...captions].join(", ")}. Hold to edit conversion.`);
        }
        const stock = defaultAssignments(page.mode, code);
        if (KEYPAD_DATA.angleConversions[stock.H]) {
          const label = key.parentElement.querySelector(`.advanced-legend[data-key-code="${code}"] .number-page-h`);
          if (label?.firstChild?.nodeType === Node.TEXT_NODE) {
            label.firstChild.textContent = functionLegend(stock.H, stock, {}, "H", pageUnits);
          }
          const face = key.querySelector(".h-lab");
          if (face?.firstChild?.nodeType === Node.TEXT_NODE) face.firstChild.textContent = functionLegend(stock.H, stock, {}, "H", pageUnits);
        }
        continue;
      }
      const labels = key.querySelector(".legend");
      labels.replaceChildren();
      const pairedTrig = config.G && config.F && [211, 212, 213].includes(custom.G) && custom.F === custom.G + 20;
      const pairedPercent = custom.Macro == null && custom.G === 67 && custom.F === 65 && config.G && config.F;
      labels.classList.toggle("tight", pairedTrig || pairedPercent);
      const holdShifts = ["G", "F"].filter(slot => config[slot] && assignedHold(Number(code), slot, custom) != null);
      const sharedStorage = config.G && config.F && custom.G === 215 && custom.F === 235 &&
        assignedHold(Number(code), "G", custom) === NUMBERED_STORE_KEY &&
        assignedHold(Number(code), "F", custom) === NUMBERED_RECALL_KEY;
      const title = key.querySelector(".title");
      if (custom.Tap != null) {
        const label = functionLegend(custom.Tap, custom, {}, "Tap", pageUnits);
        if (title) {
          title.textContent = label;
          title.classList.add("custom-tap-label");
        }
        if (Number(code) === 14) {
          key.classList.add("custom-enter-tap");
          const caption = key.querySelector(".enter-horizontal");
          caption.textContent = label;
          caption.classList.add("custom-tap-label");
        }
      }
      for (const [slot, css] of [["G", "f-lab"], ["F", "g-lab"]]) {
        if (!config[slot] && !(slot === "G" && config.F && custom.Macro != null)) continue;
        if (holdShifts.includes(slot) && !(sharedStorage && slot === "F")) {
          const dot = document.createElement("span");
          dot.className = "numbered-memory-dot";
          dot.setAttribute("aria-hidden", "true");
          labels.append(dot);
        }
        const macro = slot === "G" && custom.Macro != null;
        const label = macro ? macroLetter(custom.Macro) :
          pairedPercent && slot === "G" ? "Δ" :
          pairedTrig && slot === "F" ? "⁻¹" : functionLegend(custom[slot], custom, {}, slot, pageUnits);
        if (!label || Number(code) === H_KEY) continue;
        const tag = document.createElement("span");
        tag.className = css + (macro ? " program" : "");
        if (conversionRoute(custom[slot]) && label.includes("→")) tag.classList.add("directional-conversion");
        setKeyLegend(tag, label);
        labels.append(tag);
      }
      appendFaceHLegends(labels, page.mode, code, custom, pageUnits);
      if (hasH(page.mode)) {
        const grid = Number(code) === H_KEY || Number(code) === 14 ? page.element : page.grid;
        let band = page.element.querySelector(`.advanced-legend[data-key-code="${code}"]`);
        if (!band) {
          band = document.createElement("span");
          band.className = "advanced-legend";
          band.dataset.keyCode = code;
          const [column, row] = GRID[code] || [5, 3];
          band.style.setProperty("--right-column", column);
          band.style.setProperty("--left-column", column === 1 || column === 5 ? 6 - column : column);
          band.style.setProperty("--legend-row", keypadRailIndex(page.mode, Number(code)) ?? row - 1);
          grid.append(band);
        }
        band.replaceChildren();
        band.classList.toggle("fix-legend", Number(code) === H_KEY);
        const inverse = [41, 42, 43].includes(custom.H) && custom.GH === custom.H + 17;
        const percent = custom.H === 65 && custom.GH === 67;
        band.classList.toggle("split-upper-legend", !!custom.H && !!custom.GH && !inverse && !percent);
        for (const slot of percent ? ["GH", "H"] : ["H", "GH"]) {
          if (slot === "GH" ? !config.G : Number(code) === 14) continue;
          const command = Number(code) === H_KEY && slot === "H" ? (config.F ? custom.F : null) : custom[slot];
          const label = functionLegend(command, custom, {}, Number(code) === H_KEY ? "F" : slot, pageUnits);
          if (!label) continue;
          const tag = document.createElement("span");
          if (slot === "GH") tag.className = percent ? "percent-change-cue" : "dual-shift-cue";
          else tag.className = "number-page-h";
          const text = slot === "GH" && inverse ? "⁻¹" : slot === "GH" && percent ? "Δ" : label;
          setKeyLegend(tag, [215, 235].includes(command) ? "·" + text : text);
          band.append(tag);
        }
      }
      key.setAttribute("aria-label", `${key.querySelector(".title")?.textContent ?? "Enter"}, hold to edit shifted functions`);
    }
  }
}

function rebuildKeypadPage(page) {
  for (const band of page.element.querySelectorAll(".advanced-legend")) band.remove();
  for (const key of Object.values(page.buttons)) key.remove();
  page.buttons = {};
  populateKeypadPage(page);
  updateAssignmentLegends();
  applyRollArrows();
  updateWrapCopies();
  render();
}

const NATIVE_ACTION = {
  0: 250, 1: 251, 2: 252, 3: 253, 5: 255, 6: 256, 7: 257, 8: 258,
  10: 260, 11: 261, 12: 262, 13: 263, 14: 264, 15: 265, 16: 266, 17: 267, 18: 268,
};

function explainAction(command) {
  const written = KEYPAD_DATA.help[command];
  if (written) return written;
  const reference = conversionReference(command);
  const choice = reference && conversionChoice(reference.key);
  if (choice?.category === "Tip") {
    return reference.reverse
      ? "The amount in X plus the tip. The percentage is the one set for this key."
      : "The tip on the amount in X. The bill stays in Y. The percentage is the one set for this key.";
  }
  if (choice?.category === "Custom factor") {
    const [target, source] = conversionLabels(choice);
    const [from, to] = reference.reverse ? [target, source] : [source, target];
    return `Converts X from custom unit ${from} to custom unit ${to} using the factor saved for this key.`;
  }
  const route = conversionRoute(command);
  if (route) {
    const unit = name => route.category === "Angles"
      ? { "°": "degrees", rad: "radians", gon: "gradians" }[name] ?? name
      : name;
    return `Converts X from ${route.fromName ?? unit(route.from)} to ${route.toName ?? unit(route.to)}.`;
  }
  if (command >= 300 && command < 326) return `Plays macro ${macroLetter(command - 300)}.`;
  if (command >= 600 && command < 626) return `Records macro ${macroLetter(command - 600)}. Press it again to stop.`;
  if (command >= 360 && command < 386) {
    return `Repeats macro ${macroLetter(command - 360)}. Put the count in X first. Infinity keeps going until you press a key.`;
  }
  if (command === 626) return "Stops recording.";
  const name = FUNCTION_CATALOG.get(command)?.[2];
  if (name && (command >= 500 || command === 216 || command === 236 || command === 62)) {
    return `Enters ${name} as a new number in X.`;
  }
  return name || "";
}

function keyHelpRows(mode, code, draft, keyTitle, slots) {
  const units = keypadConversionUnits(mode, code, draft);
  const rows = [];
  const add = (slot, legend, body) => {
    if (body) rows.push({ slot, legend, body });
  };
  if (!editableKey(code)) {
    add("Tap", keyTitle, KEYPAD_DATA.keyHelp[code] || "");
    return rows;
  }
  const tap = draft.Tap ?? NATIVE_ACTION[code];
  add("Tap", functionLegend(tap, draft, {}, "Tap", units) || keyTitle, explainAction(tap));
  const bound = slot => {
    if (draft.Macro != null && (slot === "G" || slot === "F")) {
      const letter = macroLetter(draft.Macro);
      add(slot, slot === "G" ? `▶${letter}` : `●${letter}`, slot === "G"
        ? `Plays macro ${letter}.`
        : `Records macro ${letter}. Press it again to stop.`);
      return;
    }
    const command = slot === "Hold" ? assignedHold(code, null, draft) : assignmentCommand(draft, slot);
    if (command == null) return;
    let body = explainAction(command);
    if (code === 15 && slot === "G" && command === 215) {
      body += " Hold this shift, then press 0–9, to store in a numbered register.";
    }
    if (code === 15 && slot === "F" && command === 235) {
      body += " Hold this shift, then press 0–9, to recall a numbered register.";
    }
    const legendSlot = slot === "Hold" ? undefined : slot;
    add(slot, functionLegend(command, draft, {}, legendSlot, units) || keyTitle, body);
  };
  if (slots.includes("F")) bound("F");
  if (slots.includes("G")) bound("G");
  if (draft.Macro != null && slots.includes("F") && slots.includes("G")) {
    const letter = macroLetter(draft.Macro);
    add("F + G", `»${letter}`, `Repeats macro ${letter}. Put the count in X first. Infinity keeps going until you press a key.`);
  }
  if (slots.includes("H")) bound("H");
  if (slots.includes("GH")) bound("GH");
  if (slots.includes("Tap")) bound("Hold");
  return rows;
}

function openAssignmentEditor(mode, code) {
  if ((!editableKey(code) && !shiftForKey(code)) || document.querySelector(".conversion-editor[open]")) return;
  cancelCurrencyOperation();
  const dialog = document.createElement("dialog");
  dialog.className = "conversion-editor";
  dialog.setAttribute("aria-labelledby", "assignment-editor-heading");
  dialog.addEventListener("close", () => dialog.remove());
  const key = assignmentKey(mode, code);
  const keyTitle = code === H_KEY ? "H" : KEYS.find(key => key.code === code).title;
  const physicalConversion = mode === "Conversions" && CONVERSIONS.some(([key]) => key === code);
  const defaults = physicalConversion ? { G: conversionCode(code), F: conversionCode(code, true) } : defaultAssignments(mode, code);
  let draft = { ...(keyAssignments[key] ?? defaults) };
  const config = pageConfig(mode);
  const slots = !editableKey(code) ? [] :
    ["Tap", "G", "F", "H", "GH"].filter(slot => slot === "Tap" || (slot === "GH" ? config.H && config.G : config[slot]));

  const constantPrefix = "Constants / ";
  const financialPrefix = "Financial / ";
  const categories = Object.keys(KEYPAD_DATA.catalog);
  const macroCategories = ["Macro Playback", "Macro Recording", "Macro Iteration"];
  const restoreScopes = [
    ["Restore Key", "Restore the original assignments for this key?"],
    ["Restore Keypad", "Restore the original assignments and shift keys for this keypad?"],
    ["Restore All Keypads", "Restore every keypad to its original layout and remove custom keypads? Your stack, registers, macros, and settings stay."]
  ];

  function setAssignment(slot, command) {
    if (slot === "G" || slot === "F") delete draft.Macro;
    if (slot === "Macro" && command != null) {
      delete draft.G;
      delete draft.F;
    }
    if (command == null && slot !== "Hold") delete draft[slot];
    else draft[slot] = command ?? 115;
  }

  function configureConversion(slot) {
    const freeCustomPair = () => nextFreeCustomPair(Object.values(configuredConversions));
    let id;
    editConversion(dialog, choice => {
      id ??= Math.max(99, ...Object.keys(configuredConversions).map(Number)) + 1;
      if (slot) setAssignment(slot, conversionCode(id));
      else {
        delete draft.Macro;
        draft.G = conversionCode(id);
        draft.F = conversionCode(id, true);
      }
      save({ [id]: choice });
    }, { nextCustomPair: freeCustomPair, single: !!slot, backToKey: () => screen(slot) });
  }

  function restore(scope) {
    if (scope === 2) {
      for (const id of Object.keys(keyAssignments)) delete keyAssignments[id];
      for (const id of Object.keys(configuredConversions)) delete configuredConversions[id];
      saveConversions();
      try { localStorage.setItem(assignmentStorage, JSON.stringify(keyAssignments)); } catch {}
      pageConfigs = factoryKeypadModes.map(defaultPage);
      installKeypadPages(factoryKeypadModes.includes(mode) ? mode : "Classic");
      dialog.close();
      return;
    }
    for (const id of Object.keys(keyAssignments)) {
      if (scope === 1 ? id.startsWith(mode + ".") : id === key) delete keyAssignments[id];
    }
    if (mode === "Conversions" && scope === 1) {
      for (const id of Object.keys(configuredConversions).map(Number)) {
        if (id < 100) delete configuredConversions[id];
      }
    } else if (physicalConversion) delete configuredConversions[code];
    saveKeyAssignments();
    if (scope === 1) {
      Object.assign(config, defaultPage(mode));
      installKeypadPages(mode);
    } else rebuildKeypadPage(keypadPages.find(page => page.mode === mode));
    dialog.close();
  }

  function screen(slot, category, restoreScope) {
    const tipRates = new Set([...slots.map(name => draft[name]), assignedHold(code, null, draft)]
      .map(command => tipAction(command)?.rate).filter(rate => rate != null));
    const rootTitle = tipRates.size === 1 ? `Tip ${[...tipRates][0]}%` : `Edit ${keyTitle}`;
    const title = macroCategories.includes(category) ? category.slice(6)
      : category?.replace(constantPrefix, "").replace(financialPrefix, "")
        ?? slot ?? rootTitle;
    const back = slot ? () => {
      if (slot === "Restore") screen(restoreScope == null ? undefined : slot);
      else if (category?.startsWith(constantPrefix)) screen(slot, "Constants");
      else if (category?.startsWith(financialPrefix)) screen(slot, "Financial");
      else if (macroCategories.includes(category)) screen(slot, "Macro");
      else screen(category ? slot : undefined);
    } : undefined;
    const { list } = renderKeyEditorPage(dialog, title, back, slot ? undefined : () => screen("Help"));
    if (slot === "Help") {
      for (const row of keyHelpRows(mode, code, draft, keyTitle, slots)) {
        const block = document.createElement("section");
        block.className = "key-help-entry";
        const name = document.createElement("h3");
        const mark = document.createElement("span");
        mark.className = "slot " + (row.slot === "F" ? "f" : row.slot === "H" ? "h" : row.slot.includes("G") ? "g" : "");
        mark.textContent = row.slot;
        name.append(mark, ` · ${row.legend}`);
        const body = document.createElement("p");
        body.textContent = row.body;
        block.append(name, body);
        list.append(block);
      }
      return;
    }
    if (slot === "Keypad") {
      if (category === "Delete") {
        button(list, "Delete this keypad", () => {
          if (pageConfigs.length < 2) return;
          const index = pageConfigs.indexOf(config);
          pageConfigs.splice(index, 1);
          for (const id of Object.keys(keyAssignments)) if (id.startsWith(mode + ".")) delete keyAssignments[id];
          if (mode === "Conversions") {
            for (const id of Object.keys(configuredConversions).map(Number)) if (id < 100) delete configuredConversions[id];
          }
          saveKeyAssignments();
          dialog.close();
          installKeypadPages(pageConfigs[Math.min(index, pageConfigs.length - 1)].mode);
        });
      } else if (category === "Add Keypad") {
        function addPage(template) {
          const id = template ?? "custom-" + Array.from(crypto.getRandomValues(new Uint32Array(4)),
            word => word.toString(16).padStart(8, "0")).join("");
          if (KEYPAD_MODES.includes(id)) return;
          pageConfigs.splice(pageConfigs.indexOf(config) + 1, 0, defaultPage(id));
          dialog.close();
          installKeypadPages(id);
        }
        button(list, "Blank", () => addPage());
        for (const template of factoryKeypadModes) {
          const option = button(list, template, () => addPage(template));
          option.disabled = KEYPAD_MODES.includes(template);
        }
      } else {
        for (const shift of ["G", "F", "H"]) button(list, (config[shift] ? "Remove " : "Add ") + shift, () => {
          config[shift] = !config[shift];
          dialog.close();
          installKeypadPages(mode);
        });
        button(list, "Add Keypad…", () => screen("Keypad", "Add Keypad"));
        if (pageConfigs.length > 1) button(list, "Delete Keypad…", () => screen("Keypad", "Delete"));
      }
      return;
    }
    if (slot === "Restore") {
      if (restoreScope == null) {
        restoreScopes.forEach(([label], scope) => button(list, label, () => screen(slot, undefined, scope)));
      } else {
        const [label, message] = restoreScopes[restoreScope];
        const explanation = document.createElement("p");
        explanation.textContent = message;
        list.append(explanation);
        button(list, label, () => restore(restoreScope));
        button(list, "Cancel", () => screen(slot));
      }
      return;
    }
    if (slot) {
      const choose = command => {
        setAssignment(slot, command);
        save();
        screen();
      };
      if (category === "Constants") {
        for (const name of categories.filter(name => name.startsWith(constantPrefix)).sort()) {
          button(list, name.slice(constantPrefix.length), () => screen(slot, name));
        }
      } else if (category === "Financial") {
        for (const name of categories.filter(name => name.startsWith(financialPrefix)).sort()) {
          button(list, name.slice(financialPrefix.length) + "…", () => screen(slot, name));
        }
        for (const [command, legend, name] of KEYPAD_DATA.catalog[category]) {
          button(list, `${legend} · ${name}`, () => choose(command));
        }
      } else if (category === "Macro") {
        for (const name of macroCategories) button(list, name.slice(6), () => screen(slot, name));
        button(list, "Stop Recording", () => choose(626));
      } else if (category) {
        for (const [command, legend, name] of KEYPAD_DATA.catalog[category]) {
          if (command !== 626) button(list, `${legend} · ${name}`, () => choose(command));
        }
      } else {
        button(list, slot === "Tap" ? `Original · ${keyTitle}` : "None", () => choose(null));
        if (slot === "Hold" && Object.hasOwn(draft, slot)) {
          button(list, "Original Hold Action", () => {
            delete draft[slot];
            save();
            screen();
          });
        }
        if (slot === "Macro") {
          for (let index = 0; index < 26; index++) button(list, macroLetter(index), () => choose(index));
        } else {
          button(list, "Conversion…", () => configureConversion(slot));
          const names = categories.filter(name => name !== "Conversions" && !name.startsWith(constantPrefix) && !name.startsWith(financialPrefix) && !macroCategories.includes(name));
          for (const name of [...names, "Constants", "Macro"].sort()) button(list, name, () => screen(slot, name));
        }
      }
      return;
    }
    const hasPair = slots.includes("G") && slots.includes("F") && pairedConversion(draft);
    const conversionPair = () => button(list, "Conversion Pair…", () => configureConversion());
    if (hasPair) conversionPair();
    const units = keypadConversionUnits(mode, code, draft);
    for (const name of slots.filter(slot => slot !== "Tap")) {
      const macro = draft.Macro;
      const label = macro != null && (name === "G" || name === "F")
        ? `${name === "G" ? "Play" : "Record"} ${macroLetter(macro)}`
        : functionLegend(draft[name], draft, {}, name, units, true) || "None";
      button(list, `${name} · ${label}`, () => screen(name));
    }
    const swap = (a, b) => {
      [draft[a], draft[b]] = [assignmentCommand(draft, b), assignmentCommand(draft, a)];
      if (draft[a] == null) delete draft[a];
      if (draft[b] == null) delete draft[b];
      save();
      screen();
    };
    if (draft.Macro == null && slots.includes("G") && slots.includes("F")) {
      for (const [from, to] of [["G", "F"], ["F", "G"]]) {
        const partner = KEYPAD_DATA.partners[draft[from]];
        if (partner != null && draft[to] == null) {
          button(list, `Add ${functionLegend(partner)} to ${to}`, () => { draft[to] = partner; save(); screen(); });
        }
      }
      button(list, "Swap F and G", () => swap("F", "G"));
    }
    if (slots.includes("GH")) {
      button(list, "Swap H and GH", () => swap("H", "GH"));
    }
    if (slots.includes("G") && slots.includes("F")) {
      if (!hasPair) conversionPair();
      button(list, draft.Macro == null ? "Macro" : `Macro · ${macroLetter(draft.Macro)}`, () => screen("Macro"));
    }
    if (slots.includes("Tap")) {
      const label = functionLegend(draft.Tap, draft, {}, "Tap", units, true) || keyTitle;
      button(list, `Tap · ${label}`, () => screen("Tap"));
      const holdLabel = functionLegend(assignedHold(code, null, draft), undefined, {}, undefined, units, true) || "None";
      button(list, `Hold · ${holdLabel}`, () => screen("Hold"));
    }
    button(list, "Keypad…", () => screen("Keypad"));
    button(list, "Restore…", () => screen("Restore"));
  }

  function save(conversions) {
    if (Object.keys(draft).length === Object.keys(defaults).length &&
        Object.entries(draft).every(([slot, value]) => value === defaults[slot])) delete keyAssignments[key];
    else keyAssignments[key] = { ...draft };
    saveKeyAssignments(conversions);
    rebuildKeypadPage(keypadPages.find(page => page.mode === mode));
  }

  function button(parent, label, action) {
    const control = document.createElement("button");
    control.type = "button";
    control.textContent = label;
    control.onclick = action;
    parent.append(control);
    return control;
  }

  screen();
  document.body.append(dialog);
  dialog.showModal();
}

updateAssignmentLegends();

let keypadPointer = null;
let wrapTarget = null;
const wrapCopies = [];

function updateWrapCopies() {
  for (const copy of wrapCopies.splice(0)) copy.remove();
  for (const [page, prepend] of [[keypadPages.at(-1), true], [keypadPages[0], false]]) {
    const copy = page.element.cloneNode(true);
    copy.inert = true;
    copy.setAttribute("aria-hidden", "true");
    for (const key of copy.querySelectorAll(".key.down")) key.classList.remove("down");
    wrapCopies.push(copy);
    if (prepend) keypadTrack.prepend(copy);
    else keypadTrack.append(copy);
  }
}

function installKeypadPages(mode) {
  scheduleCompanionConfiguration();
  finishKeypadWrap();
  try { localStorage.setItem(pageStorage, JSON.stringify(pageConfigs)); } catch {}
  KEYPAD_MODES.splice(0, KEYPAD_MODES.length, ...pageConfigs.map(page => page.mode));
  keypadTrack.replaceChildren();
  keypadIndicators.replaceChildren();
  keypadPages.splice(0, keypadPages.length, ...KEYPAD_MODES.map(createKeypadPage));
  for (const page of keypadPages) populateKeypadPage(page);
  updateAssignmentLegends();
  applyRollArrows();
  updateWrapCopies();
  hArmed = hWithG = false;
  calc.resetKeypadShifts();
  selectKeypadPage(mode);
}

function finishKeypadWrap() {
  if (wrapTarget === null) return;
  wrapTarget = null;
  keypadTrack.classList.add("dragging");
  moveKeypadTrack();
  keypadTrack.getBoundingClientRect();
  keypadTrack.classList.remove("dragging");
}

let indicatorFrame = 0;
let selectedKeypadDot;

function showKeypadDot(position) {
  const count = keypadPages.length;
  if (!count) return;
  const index = (Math.round(position) % count + count) % count;
  const dot = keypadPages[index].indicator;
  if (dot === selectedKeypadDot) return;
  selectedKeypadDot?.classList.remove("selected");
  dot.classList.add("selected");
  selectedKeypadDot = dot;
}

function followAnimatedKeypadDot() {
  const width = keypadTrack.clientWidth;
  if (width) {
    const transform = new DOMMatrixReadOnly(getComputedStyle(keypadTrack).transform);
    showKeypadDot(-transform.m41 / width - 1);
  }
  indicatorFrame = requestAnimationFrame(followAnimatedKeypadDot);
}

keypadTrack.addEventListener("transitionrun", event => {
  if (event.target !== keypadTrack || event.propertyName !== "transform") return;
  cancelAnimationFrame(indicatorFrame);
  followAnimatedKeypadDot();
});
for (const type of ["transitionend", "transitioncancel"]) {
  keypadTrack.addEventListener(type, event => {
    if (event.target !== keypadTrack || event.propertyName !== "transform") return;
    cancelAnimationFrame(indicatorFrame);
    if (type === "transitionend") {
      finishKeypadWrap();
      showKeypadDot(KEYPAD_MODES.indexOf(keypadMode));
    }
  });
}
updateWrapCopies();

function selectKeypadPage(mode, wrap = null, save = selected === null && !liveMirrorEnabled, mirror = false) {
  finishKeypadWrap();
  wrapTarget = wrap;
  if (keypadMode !== mode) {
    cancelCurrencyOperation();
    const previousKeypad = keypadMode;
    keypadMode = mode;
    const config = pageConfig(mode);
    if (!isUsingLiveCalculator() && ((!config.G && calc.model.fMode) || (!config.F && calc.model.gMode))) calc.resetKeypadShifts();
    if (save) {
      try { localStorage.setItem(keypadModeStorage, mode); } catch {}
    }
    if (mirror && isUsingLiveCalculator() && mirrorPredictionReady) {
      sendMirrorKey(-3, false, previousKeypad);
    }
    hArmed = hWithG = false;
  }
  render();
  if (wrap !== null) {
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) finishKeypadWrap();
    else setTimeout(() => { if (wrapTarget === wrap) finishKeypadWrap(); }, 320);
  }
}

function moveKeypadTrack(offset = 0) {
  const position = wrapTarget ?? KEYPAD_MODES.indexOf(keypadMode);
  keypadTrack.style.transform = `translateX(calc(${-100 * (position + 1)}% + ${offset}px))`;
  if (keypadTrack.classList.contains("dragging") ||
      !selectedKeypadDot?.isConnected ||
      matchMedia("(prefers-reduced-motion: reduce)").matches) {
    const width = keypadTrack.clientWidth;
    showKeypadDot(width ? position - offset / width : position);
  }
}

// The drawn caps leave room for rims and legends. Resolve the rest of the
// touch surface to the same columns, with the advanced legend band below.
function edgeKeyAt(x, y) {
  const page = keypadPages.find(page => page.mode === keypadMode);
  const keys = Object.values(page.buttons).filter(button => !button.disabled).map(button => {
    const rect = button.getBoundingClientRect();
    return { button, rect, center: rect.left + rect.width / 2 };
  }).filter(({ rect }) => rect.width > 0 && rect.height > 0);
  if (!keys.length) return null;
  const nearest = keys.reduce((left, right) => Math.abs(x - left.center) <= Math.abs(x - right.center) ? left : right);
  const column = keys.filter(key => Math.abs(key.center - nearest.center) < 1).sort((a, b) => a.rect.top - b.rect.top);
  const legendBand = page.element.classList.contains("advanced") && !nearest.button.classList.contains("key-rail");
  return (column.find(({ rect }, index) => {
    const next = column[index + 1];
    return !next || y < (legendBand ? rect.bottom : (rect.bottom + next.rect.top) / 2);
  }) ?? nearest).button;
}

watch.addEventListener("pointerdown", event => {
  if (keypadPointer || displayExpanded() || !event.isPrimary || event.button !== 0 ||
      document.querySelector(".conversion-editor[open]")) return;
  if (lcd.contains(event.target)) return;
  if (event.clientY < keypadViewport.getBoundingClientRect().top) {
    startDisplayPress(event);
    return;
  }
  if (wrapTarget !== null) return;
  const key = event.target.closest("[data-key-code]") ?? edgeKeyAt(event.clientX, event.clientY);
  const code = key ? Number(key.dataset.keyCode) : null;
  const pointer = { id: event.pointerId, x: event.clientX, y: event.clientY, code, moved: false, heldCommand: false };
  keypadPointer = pointer;
  watch.setPointerCapture(event.pointerId);
  event.preventDefault();
  keypadTrack.classList.add("dragging");
  if (code === null) return;
  held.add(code);
  syncKeys();
  if (isUsingLiveCalculator() && !liveMirrorFrame) return;
  const model = visibleCalculator().model;
  const armed = isUsingLiveCalculator() && liveMirrorFrame ? mirrorShift.armed : hArmed;
  const choosingArgument = model.awaitingFixDigit || RetroRPN.awaitingNumberedRegister(model);
  const command = choosingArgument ? null : holdCommand(code);
  const editable = !choosingArgument && (shiftForKey(code) || (!armed && !model.fMode && !model.gMode));
  if (isUsingLiveCalculator() && (editable || command !== null)) {
    pointer.timer = setTimeout(() => {
      if (keypadPointer !== pointer || pointer.moved) return;
      if (!editable) {
        pointer.heldCommand = true;
        sendMirrorKey(code, true);
      } else if (command === null) {
        pointer.heldCommand = true;
        openAssignmentEditorFromHold(pointer);
      } else {
        // Wait for release on dual-purpose holds so opening the editor never executes a Watch action.
        pointer.liveHoldReady = true;
        pointer.timer = setTimeout(() => {
          if (keypadPointer !== pointer || pointer.moved) return;
          pointer.heldCommand = true;
          openAssignmentEditorFromHold(pointer);
        }, 1050);
      }
    }, 450);
    return;
  }
  if (!isUsingLiveCalculator() && (editable || command !== null)) {
    pointer.timer = setTimeout(() => {
      if (keypadPointer !== pointer || pointer.moved) return;
      if (editable && command !== null) {
        pointer.previewingHold = true;
        performHold(command, true);
        pointer.timer = setTimeout(() => {
          if (keypadPointer !== pointer || pointer.moved) return;
          pointer.heldCommand = true;
          pointer.previewingHold = false;
          finishHoldPreview(true);
          openAssignmentEditorFromHold(pointer);
        }, 1050);
      } else {
        pointer.heldCommand = true;
        if (editable) openAssignmentEditorFromHold(pointer);
        else performHold(command);
      }
    }, 450);
  }
});

const keypadTapDrift = 12;

watch.addEventListener("pointermove", event => {
  const pointer = keypadPointer;
  if (!pointer || pointer.id !== event.pointerId || pointer.heldCommand || pointer.previewingHold) return;
  const dx = event.clientX - pointer.x;
  const dy = event.clientY - pointer.y;
  if (!pointer.moved) {
    if (Math.hypot(dx, dy) <= keypadTapDrift) return;
    pointer.moved = true;
    clearTimeout(pointer.timer);
    held.delete(pointer.code);
    clearHighlights();
  }
  const width = keypadViewport.clientWidth;
  const offset = Math.abs(dx) > Math.abs(dy) ? Math.min(width, Math.max(-width, dx)) : 0;
  moveKeypadTrack(offset);
});

function releaseKeypadPointer(pointer) {
  keypadPointer = null;
  clearTimeout(pointer.timer);
  held.delete(pointer.code);
  syncKeys();
  keypadTrack.classList.remove("dragging");
  if (watch.hasPointerCapture(pointer.id)) watch.releasePointerCapture(pointer.id);
}

function openAssignmentEditorFromHold(pointer) {
  releaseKeypadPointer(pointer);
  moveKeypadTrack();
  openAssignmentEditor(keypadMode, pointer.code);
}

function endKeypadPointer(event) {
  const pointer = keypadPointer;
  if (!pointer || pointer.id !== event.pointerId) return;
  releaseKeypadPointer(pointer);
  if (pointer.previewingHold) {
    finishHoldPreview(event.type !== "pointerup");
  } else if (event.type === "pointerup" && !pointer.heldCommand) {
    const dx = event.clientX - pointer.x;
    const dy = event.clientY - pointer.y;
    if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) >= 22) {
      const next = KEYPAD_MODES.indexOf(keypadMode) + (dx < 0 ? 1 : -1);
      const count = KEYPAD_MODES.length;
      selectKeypadPage(KEYPAD_MODES[(next + count) % count], next < 0 || next >= count ? next : null, selected === null && !liveMirrorEnabled, true);
      return;
    }
    if (!pointer.moved && Math.hypot(dx, dy) <= keypadTapDrift && pointer.code !== null) {
      if (pointer.liveHoldReady) sendMirrorKey(pointer.code, true);
      else userPress(pointer.code);
    }
  }
  moveKeypadTrack();
}

watch.addEventListener("pointerup", endKeypadPointer);
watch.addEventListener("pointercancel", endKeypadPointer);
watch.addEventListener("lostpointercapture", endKeypadPointer);
watch.addEventListener("contextmenu", event => event.preventDefault());
watch.addEventListener("dragstart", event => event.preventDefault());



function watchStopwatchFrame() {
  if (stopwatchStarted === null) return;
  syncRows(lcd, 1, false);
  stopwatchFrame = requestAnimationFrame(watchStopwatchFrame);
}

function startStopwatch() {
  if (!stopwatchUnlocked || stopwatchStarted !== null) return;
  stopwatchStarted = performance.now();
  stopwatchElapsed = null;
  cancelCurrencyOperation();
  stopPlay();
  renderLcd();
  stopwatchFrame = requestAnimationFrame(watchStopwatchFrame);
}

function stopStopwatch() {
  if (stopwatchStarted === null) return;
  stopwatchElapsed = Math.floor(Math.max(0, performance.now() - stopwatchStarted));
  stopwatchStarted = null;
  cancelAnimationFrame(stopwatchFrame);
  const seconds = stopwatchElapsed / 1000;
  if (isUsingLiveCalculator()) sendMirrorKey(-4, false, undefined, seconds);
  else calc.pushStopwatchResult(seconds);
  statePane = "stack";
  render();
  saveCalculatorState();
}

watch.parentElement.addEventListener("pointerdown", event => {
  if (stopwatchStarted === null) return;
  event.preventDefault();
  event.stopImmediatePropagation();
  stopStopwatch();
}, true);

function endDisplayPress(event) {
  const press = displayPress;
  if (!press || event.pointerId !== press.id) return;
  displayPress = null;
  clearTimeout(press.timer);
  if (event.type === "pointerup") {
    const dx = event.clientX - press.x;
    const dy = event.clientY - press.y;
    if (!press.expanded && Math.abs(dx) >= 22 && Math.abs(dx) > Math.abs(dy)) {
      if (press.ready) renderLcd();
      if (dx < 0) undoOne();
      else redoOne();
      return;
    }
    if (!press.moved && Math.hypot(dx, dy) <= 9) {
      if (press.ready) startStopwatch();
      else if (press.author) {
        showsPortrait = true;
        renderLcd();
      } else {
        showsPortrait = false;
        stopwatchElapsed = null;
        if (isUsingLiveCalculator()) mirrorDisplayExpanded = !mirrorDisplayExpanded;
        else calc.pressDisplay();
        render();
      }
      return;
    }
  }
  if (press.ready) renderLcd();
}

for (const type of ["pointerup", "pointercancel", "lostpointercapture"]) {
  lcd.addEventListener(type, endDisplayPress);
}
lcd.addEventListener("pointermove", event => {
  const press = displayPress;
  if (!press || press.moved || event.pointerId !== press.id ||
      Math.hypot(event.clientX - press.x, event.clientY - press.y) <= 9) return;
  press.moved = true;
  clearTimeout(press.timer);
  if (press.ready) {
    press.ready = false;
    renderLcd();
  }
});

lcd.addEventListener("contextmenu", event => event.preventDefault());
lcd.addEventListener("dragstart", event => event.preventDefault());

lcd.addEventListener("pointerdown", startDisplayPress);

function startDisplayPress(event) {
  if (isUsingLiveCalculator() && !liveMirrorFrame) return;
  if (displayPress || !event.isPrimary || event.button !== 0 || showsSettings || showsOutpost ||
      event.target.closest(".credit-title, .portrait-howdy, .lcd-register-tabs, .lcd-storage-panel")) return;
  event.preventDefault();
  const expanded = displayExpanded();
  const press = {
    id: event.pointerId, x: event.clientX, y: event.clientY, expanded,
    author: expanded && !showsPortrait && !!event.target.closest(".credit-name"),
    moved: false, ready: false,
  };
  displayPress = press;
  if (event.isTrusted) lcd.setPointerCapture(event.pointerId);
  if (stopwatchUnlocked && !expanded) {
    press.timer = setTimeout(() => {
      if (displayPress !== press || press.moved) return;
      press.ready = true;
      renderLcd();
    }, 450);
  }
}

function svgEl(viewBox) {
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("viewBox", viewBox);
  svg.setAttribute("aria-hidden", "true");
  return svg;
}

function cuePair(marks) {
  const pair = document.createElement("span");
  pair.className = "cue";
  pair.setAttribute("aria-hidden", "true");
  marks.forEach((mark) => pair.append(mark));
  return pair;
}

function filled(tag, attrs, color) {
  const el = document.createElementNS("http://www.w3.org/2000/svg", tag);
  Object.entries(attrs).forEach(([key, value]) => el.setAttribute(key, value));
  el.setAttribute("fill", color);
  return el;
}

function playTriangle() {
  const svg = svgEl("0 0 9 10");
  svg.append(filled("path", { d: "M0 0.3 L8.4 5 L0 9.7 Z" }, "var(--program)"));
  return svg;
}

function iterateMark() {
  const svg = svgEl("0 0 12 10");
  svg.append(filled("path", { d: "M0 0.3 L4.8 5 L0 9.7 Z M5.6 0.3 L10.4 5 L5.6 9.7 Z" }, "var(--g-shadow)"));
  return svg;
}

function recordDot() {
  const svg = svgEl("0 0 10 10");
  svg.append(filled("circle", { cx: "5", cy: "5", r: RECORD_MARK_RADIUS }, "var(--program)"));
  return svg;
}

function stopSquare() {
  const svg = svgEl("0 0 10 10");
  const side = RECORD_MARK_RADIUS * Math.sqrt(Math.PI);
  const inset = (10 - side) / 2;
  svg.append(filled("rect", { x: inset, y: inset, width: side, height: side }, "var(--f-shadow)"));
  return svg;
}

function labelFor(spec, config) {
  if (spec.role === "h") return "H, advanced shift" + (config.F ? ", F fixed decimals" : "");
  if (spec.code === 4) return "g, play" + (config.F ? ", iterate" : "");
  if (spec.code === 9) return "f, record" + (config.G ? ", stop" : "");
  if (spec.code === 14) {
    return ["enter", "hold for exponent entry", config.G && "g clear x", config.F && "f delete",
      config.H && "h clear stack"].filter(Boolean).join(", ");
  }
  const parts = [spec.title];
  if (spec.f && (config.G || (config.F && defaultAssignments(config.mode, spec.code).Macro != null))) parts.push("g " + spec.f);
  if (spec.g && config.F) parts.push("f " + spec.g);
  return parts.join(", ");
}

function layoutWatch() {
  const size = watch.clientWidth;
  const height = watch.clientHeight;
  const inset = Math.max(12, size * 0.045);
  const gap = Math.max(1.5, (size - inset * 2) * 0.008) + 1;
  const displayGap = gap;
  // Whole CSS pixels keep the swipe track and its clip edge aligned at rest.
  const keypadWidth = Math.max(1, Math.round(size - inset * 2));
  const keyWidth = (keypadWidth - gap * 4) / 5;
  const keyGap = Math.max(2, keypadWidth * 0.012);
  const full = displayExpanded();
  const expandedStack = full && !showsSettings && !showsPortrait;
  const heightReferenceLabelWidth = full ? Math.min(28, Math.max(16, keypadWidth * 0.09)) : 0;
  const stackLabelWidth = Math.min(21, Math.max(12, keypadWidth * 0.07));
  const compactStorage = expandedStack && expandedPane === "storage";
  const labelWidth = expandedStack ? (expandedPane === "tvm" ? Math.max(24, stackLabelWidth) : stackLabelWidth)
    : heightReferenceLabelWidth;
  const heightReferenceCell = Math.max(1, (keypadWidth - 6 - 13 - 2) / 7);
  const indicatorSpace = !full ? 8 : expandedStack ? 9 : 15;
  const labelGap = expandedStack ? 1 : 0;
  const horizontalPadding = full ? 6 : 5;
  const digitWidth = compactStorage ? keypadWidth - horizontalPadding - 24 : keypadWidth - horizontalPadding - indicatorSpace;
  const cellWidth = Math.max(1, (digitWidth - labelWidth - labelGap) / DISPLAY_CELL_COUNT);
  const digitNatural = Math.max(1, heightReferenceCell - heightReferenceLabelWidth / 7) * (53 / 43) - (full ? 0 : 2);
  const displayHeight = heightReferenceCell * (53 / 43) + 6;
  const bottomInset = Math.max(8, inset - (size - height) * 0.4);
  const stackHeight = Math.max(1, height - inset - bottomInset);
  prewarmPortrait(keypadWidth, stackHeight);
  const lcdHeight = full ? stackHeight : displayHeight;
  const creditH = full ? Math.max(22, keypadWidth * 0.075) : 0;
  const rows = full ? (compactStorage || expandedPane === "stats" ? 6 : 5) : 1;
  const tabsHeight = expandedStack && !showsOutpost ? Math.max(22, keypadWidth * 0.09) : 0;
  const rowArea = Math.max(1, lcdHeight - 4 - creditH - tabsHeight);
  const fittedHeight = Math.max(1, (rowArea - (rows - 1) * (compactStorage ? 3 : 1)) / rows);
  const digitH = Math.min(compactStorage ? cellWidth * (53 / 43) : digitNatural, fittedHeight);
  face.style.left = (size - keypadWidth) / 2 + "px";
  face.style.width = keypadWidth + "px";
  face.style.top = inset + "px";
  face.style.gap = full ? "0px" : displayGap + "px";
  face.style.height = stackHeight + "px";
  lcd.style.height = lcdHeight + "px";
  lcd.style.flex = "none";
  lcd.style.setProperty("--cell-w", cellWidth + "px");
  lcd.style.setProperty("--digit-h", digitH + "px");
  lcd.style.setProperty("--label-w", labelWidth + "px");
  lcd.style.setProperty("--label-size", Math.min(13, Math.max(8, heightReferenceLabelWidth * 0.46)) + "px");
  lcd.style.setProperty("--credit-h", creditH + "px");
  lcd.style.setProperty("--register-tabs-h", tabsHeight + "px");
  lcd.style.setProperty("--credit-size", Math.max(7, keypadWidth * 0.042) + "px");
  keypadPager.hidden = full;
  const keypadHeight = Math.max(1, stackHeight - displayHeight - displayGap - 9);
  keypadViewport.style.height = keypadHeight + "px";
  // The pages parked off either end are clones. They need the same key
  // measurements, or their bevel gradient is invalid and only the lettering paints.
  const laidOut = [
    ...keypadPages,
    ...wrapCopies.map(element => ({ element, mode: element.dataset.mode })),
  ];
  for (const { element, mode } of laidOut) {
    element.style.setProperty("--classic-key-width", keyWidth + "px");
    if (!compactRail(mode)) {
      element.style.gap = gap + "px";
      continue;
    }
    const band = Math.max(keyGap, keypadWidth * 0.040);
    const rowHeight = Math.max(1, (keypadHeight - 4 * band) / 4);
    element.style.setProperty("--key-gap", keyGap + "px");
    element.style.setProperty("--legend-band", band + "px");
    element.style.setProperty("--key-row-gap", band + "px");
    element.style.setProperty("--advanced-key-height", rowHeight + "px");
    element.style.setProperty("--rail-key-height", rowHeight * 0.92 + "px");
    element.style.setProperty("--advanced-key-width", Math.max(1, (keypadWidth - 4 * keyGap) / 5) + "px");
  }
}

function faceSource(name, ink = false) {
  if (usesLed && !ink) return "face/led_" + name + ".svg";
  return "face/" + (ink ? "ink/" : "") + name + ".svg";
}

function glyphSource(glyph, ink, activeOnly = false) {
  let name;
  if (glyph === " " || glyph === "") name = "display_none";
  else if (glyph === "-") name = "display_neg";
  else if (glyph >= "0" && glyph <= "9") name = "display" + glyph;
  else name = "display_" + glyph;
  return faceSource(activeOnly ? "active_" + name : name, ink);
}

function savePreference(name, value) {
  scheduleCompanionConfiguration();
  try {
    localStorage.setItem("retrorpn." + name, value ? "1" : "0");
  } catch (error) {
    // Preferences still work for this visit.
  }
}

function showSettings(open) {
  showsSettings = open;
  if (!open) {
    if (isUsingLiveCalculator()) mirrorDisplayExpanded = false;
    else if (calc.model.fullscreen) calc.pressDisplay();
  }
  render();
  if (open) lcd.querySelector(".display-close")?.focus();
  else lcd.focus();
}

const DISPLAY_SETTINGS = [
  { label: "Display", value: () => usesLed ? "LED" : "LCD", change: () => {
    usesLed = !usesLed;
    savePreference("usesLed", usesLed);
    render();
  } },
  { label: "Contrast", preview: true, value: () => displayContrast === "Medium" ? "Med" : displayContrast, change: () => {
    scheduleCompanionConfiguration();
    displayContrast = CONTRAST_LEVELS[(CONTRAST_LEVELS.indexOf(displayContrast) + 1) % CONTRAST_LEVELS.length];
    try { localStorage.setItem("retrorpn.contrast", displayContrast); }
    catch (error) { /* This visit can still use the selected contrast. */ }
    render();
  } },
  { label: "Angles", value: () => calc.angleUnit, change: () => {
    const units = Object.keys(ANGLE_UNITS);
    scheduleCompanionConfiguration();
    calc.angleUnit = units[(units.indexOf(calc.angleUnit) + 1) % units.length];
    try { localStorage.setItem("retrorpn.angleUnit", calc.angleUnit); }
    catch (error) { /* This visit can still use the selected unit. */ }
    render();
  } },
  { label: "Stack", value: () => stackXOnTop ? "Top down" : "Bottom up", change: flipStackOrder },
  { label: "Keypad", value: () => leftHanded ? "Left-handed" : "Right-handed", change: () => {
    leftHanded = !leftHanded;
    savePreference("leftHanded", leftHanded);
    render();
  } },
  { label: "Dynamic labels", value: () => shiftLabels ? "On" : "Off", change: () => {
    shiftLabels = !shiftLabels;
    savePreference("shiftLabels", shiftLabels);
    render();
  } },
];

function displayCloseButton(label, action) {
  const close = document.createElement("button");
  close.type = "button";
  close.className = "display-close";
  close.textContent = "×";
  close.setAttribute("aria-label", label);
  close.addEventListener("click", action);
  return close;
}

function settingsPage() {
  const page = document.createElement("section");
  page.className = "display-settings";
  page.setAttribute("aria-label", "Settings");
  page.append(displayCloseButton("Close settings", () => showSettings(false)));

  for (const setting of DISPLAY_SETTINGS) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "setting-row";
    const label = document.createElement("span");
    label.textContent = setting.label;
    const value = document.createElement("strong");
    value.className = "setting-value";
    button.append(label, value);
    if (setting.preview) {
      button.classList.add("contrast-setting");
      const preview = document.createElement("span");
      preview.className = "contrast-preview";
      preview.setAttribute("aria-hidden", "true");
      for (const digit of "42") {
        const cell = document.createElement("span");
        cell.className = "cell";
        cell.dataset.digit = digit;
        const glyph = document.createElement("img");
        glyph.className = "glyph";
        glyph.alt = "";
        cell.append(glyph);
        preview.append(cell);
      }
      button.append(preview);
    }
    button.addEventListener("click", setting.change);
    page.append(button);
  }
  return page;
}

// Held so the browser keeps the decoded sprites after the zeroed screen has painted.
const preloadedFaces = [];

function preloadFaces() {
  const names = [
    "display0", "display1", "display2", "display3", "display4",
    "display5", "display6", "display7", "display8", "display9",
    "display_none", "display_neg", "display_e", "display_f", "display_i",
    "display_n", "display_o", "display_r", "dot",
    "sym_editing", "sym_editing_none", "sym_f", "sym_f_none",
    "sym_g", "sym_g_none", "sym_rec", "sym_rec_none", "sym_h", "sym_h_none",
  ];
  const urls = [];
  for (const name of names) {
    urls.push("face/" + name + ".svg");
    if (!name.startsWith("sym_")) urls.push("face/ink/" + name + ".svg");
  }
  for (const src of urls) {
    const image = new Image();
    image.decoding = "async";
    preloadedFaces.push(image);
    image.src = src;
    if (image.decode) image.decode().catch(() => {});
  }
}

function sameFace(img, src) {
  const current = img.getAttribute("src") || "";
  return current === src || current.endsWith(src);
}

function visualRegister(row, rows) {
  if (rows < 5 || stackXOnTop) return row;
  return rows - 1 - row;
}

function inactiveSegmentOpacity(ink = false) {
  return ink || displayContrast === "Low" ? 1 : displayContrast === "Medium" ? 0.60 : 0;
}

function syncGlyph(cell, symbol, ink, inactiveOpacity) {
  const glyph = cell.querySelector(".glyph");
  glyph.hidden = !ink && (symbol === " " || symbol === "");
  glyph.classList.toggle("lit-segment", !ink && !glyph.hidden);
  if (!glyph.hidden) {
    const src = glyphSource(symbol, ink, !ink);
    if (!sameFace(glyph, src)) glyph.src = src;
  }
  let ghost = cell.querySelector(".ghost-glyph");
  if (!ink && inactiveOpacity > 0) {
    if (!ghost) {
      ghost = document.createElement("img");
      ghost.className = "ghost-glyph";
      ghost.alt = "";
      glyph.before(ghost);
    }
    const src = faceSource("ghost_segments");
    if (!sameFace(ghost, src)) ghost.src = src;
    ghost.style.opacity = inactiveOpacity;
  } else if (ghost) {
    ghost.remove();
  }
}

function stopwatchReadout() {
  if (displayPress?.ready) return RetroRPN.renderReadout(88888888, "88888888", false);
  const elapsed = stopwatchStarted === null ? stopwatchElapsed : performance.now() - stopwatchStarted;
  if (elapsed === null) return null;
  const seconds = Math.floor(Math.max(0, elapsed)) / 1000;
  const wholeDigits = String(Math.floor(seconds)).length;
  return RetroRPN.renderReadout(seconds, seconds.toFixed(Math.min(3, Math.max(0, DISPLAY_CELL_COUNT - wholeDigits))));
}

function syncRows(root, rows, ink, registers) {
  const inactiveOpacity = inactiveSegmentOpacity(ink);
  const digitRows = root.querySelectorAll(".lcd-row");
  const shownCalculator = visibleCalculator();
  for (let row = 0; row < rows; row += 1) {
    const register = visualRegister(row, rows);
    const stopwatch = root === lcd && rows === 1 ? stopwatchReadout() : null;
    const readout = stopwatch ?? (registers ? shownCalculator.registerReadout(registers[row].value) : shownCalculator.readout(register));
    const spelled = readout.map(cell => `${cell.glyph}${cell.dot ? "." : ""}`).join("");
    digitRows[row].dataset.word = RetroRPN.calculatorWord(spelled) || "";
    if (registers) {
      const { label, value } = registers[row];
      digitRows[row].setAttribute("aria-label", `${label} ${value}`);
    }
    const cells = digitRows[row].querySelectorAll(".cell");
    for (let index = 0; index < readout.length; index += 1) {
      const cell = cells[index];
      const shown = readout[index];
      syncGlyph(cell, shown.glyph, ink, inactiveOpacity);
      let dot = cell.querySelector(".dot");
      if (shown.dot || (usesLed && !ink && inactiveOpacity > 0)) {
        const dotSrc = faceSource(shown.dot ? (usesLed && !ink ? "active_dot" : "dot") : "dot_none", ink);
        if (!dot) {
          dot = document.createElement("img");
          dot.className = "dot";
          dot.alt = "";
          cell.append(dot);
        }
        if (!sameFace(dot, dotSrc)) dot.src = dotSrc;
        dot.style.opacity = shown.dot ? 1 : inactiveOpacity;
        dot.classList.toggle("lit-segment", shown.dot && !ink);
      } else if (dot) {
        dot.remove();
      }
    }
    if (!ink && !registers && register === 0) {
      const marks = digitRows[row].querySelector(".annunciators");
      marks.classList.toggle("fix-pending", shownCalculator.model.awaitingFixDigit);
      const images = marks.querySelectorAll("img");
      const names = annunciatorNames();
      for (let index = 0; index < names.length; index += 1) {
        const inactive = names[index].endsWith("_none");
        const src = faceSource(usesLed && !inactive ? "active_" + names[index] : names[index]);
        if (images[index]) {
          if (!sameFace(images[index], src)) images[index].src = src;
          images[index].style.opacity = inactive ? inactiveOpacity : 1;
          images[index].classList.toggle("lit-segment", !inactive);
        }
      }
    }
  }
}

function createOutpost() {
  return outpostGame(() => {
    showsOutpost = false;
    showsPortrait = false;
    if (isUsingLiveCalculator()) mirrorDisplayExpanded = false;
    else if (calc.model.fullscreen) calc.pressDisplay();
    render();
  }, usesLed, () => {
    unlockStopwatch();
    configurationBridge?.postMessage({ _stopwatchUnlocked: "true" });
  }, stopwatchUnlocked);
}

function prepareOutpost() {
  // Paint the portrait first, then prepare the game's opening frame.
  requestAnimationFrame(() => setTimeout(() => {
    if (lcd.dataset.view !== "portrait" || lcd.querySelector(":scope > .outpost")) return;
    const game = createOutpost();
    game.inert = true;
    lcd.append(game);
  }, 0));
}

function closeExpandedDisplay() {
  if (isUsingLiveCalculator()) mirrorDisplayExpanded = false;
  else if (calc.model.fullscreen) calc.pressDisplay();
  render();
  lcd.focus();
}

function expandedRegisterTabs() {
  const header = document.createElement("div");
  header.className = "lcd-register-tabs";
  header.append(displayCloseButton("Close stack", closeExpandedDisplay));
  const choices = document.createElement("div");
  choices.className = "lcd-register-choices";
  choices.setAttribute("role", "group");
  choices.setAttribute("aria-label", "Registers");
  for (const [pane, label] of [["main", "Main"], ["stats", "Stats"], ["tvm", "TVM"], ["storage", "ST*"]]) {
    const button = document.createElement("button");
    button.type = "button";
    button.dataset.registerPane = pane;
    button.textContent = label;
    button.setAttribute("aria-pressed", String(expandedPane === pane));
    button.addEventListener("click", () => {
      if (expandedPane === pane) return;
      expandedPane = pane;
      render();
      lcd.querySelector(`[data-register-pane="${pane}"]`)?.focus({ preventScroll: true });
    });
    choices.append(button);
  }
  header.append(choices);
  return header;
}

function renderLcd() {
  const expanded = displayExpanded();
  const stopwatchLabel = displayPress?.ready ? "Stopwatch ready. Release to start." :
    stopwatchStarted !== null ? "Stopwatch running" :
    stopwatchElapsed !== null ? `Stopwatch, ${(Math.floor(stopwatchElapsed) / 1000).toFixed(3)} seconds` : null;
  if (isUsingLiveCalculator() && !expanded) {
    expandedPane = "main";
    lcd.classList.toggle("led-display", usesLed);
    lcd.classList.toggle("stopwatch", stopwatchLabel !== null);
    lcd.dataset.contrast = displayContrast.toLowerCase();
    lcd.classList.toggle("has-h", isAdvanced());
    lcd.setAttribute("role", liveMirrorFrame ? "button" : "region");
    lcd.tabIndex = liveMirrorFrame ? 0 : -1;
    lcd.setAttribute("aria-label", stopwatchLabel ?? (liveMirrorFrame ? "Live Apple Watch display, show registers" : "Waiting for Apple Watch"));
    if (lcd.dataset.view !== "watch-mirror") {
      lcd.dataset.view = "watch-mirror";
      lcd.replaceChildren(lcdStack(1, false));
    }
    syncRows(lcd, 1, false);
    return;
  }
  if (!expanded) {
    showsPortrait = false;
    showsOutpost = false;
    showsSettings = false;
    expandedPane = "main";
  }
  const registers = expanded ? registerEntries(expandedPane, visibleCalculator().model) : null;
  const rows = registers?.length ?? (expanded ? 5 : 1);
  const stackView = expandedPane === "main" ? (stackXOnTop ? "stack-x" : "stack-t") : `stack-${expandedPane}`;
  const view = showsSettings ? "settings" : showsOutpost ? "outpost" : showsPortrait ? "portrait" : (expanded ? stackView : "x");
  lcd.classList.toggle("led-display", usesLed);
  lcd.dataset.contrast = displayContrast.toLowerCase();
  lcd.classList.toggle("has-h", isAdvanced());
  const timing = displayPress?.ready || stopwatchStarted !== null || stopwatchElapsed !== null;
  lcd.classList.toggle("stopwatch", timing);
  lcd.setAttribute("role", expanded ? "region" : "button");
  lcd.tabIndex = showsSettings || showsPortrait ? -1 : 0;

  const fixLabel = view === "x" && calc.model.awaitingFixDigit ? "FIX, choose decimal places" : null;
  lcd.setAttribute("aria-label", stopwatchLabel ?? fixLabel ?? (showsSettings ? "Display settings" : showsOutpost ? "Outpost" : showsPortrait ? "Portrait saying Howdy!" : expanded ? "Expanded calculator display" : "Display, show the stack"));
  if (view === "portrait" && lcd.dataset.view?.startsWith("stack-") && portraitLayer?.parentElement === lcd) {
    lcd.dataset.view = view;
    for (const child of lcd.children) child.inert = child !== portraitLayer;
    prepareOutpost();
    return;
  }
  if (lcd.dataset.view !== view) {
    const prepared = showsOutpost ? lcd.querySelector(":scope > .outpost") : null;
    if (prepared) {
      for (const child of [...lcd.children]) if (child !== prepared) child.remove();
    } else {
      lcd.replaceChildren();
    }
    lcd.dataset.view = view;
    if (showsSettings) {
      lcd.append(settingsPage());
    } else if (showsOutpost) {
      const game = prepared ?? createOutpost();
      if (!prepared) lcd.append(game);
      game.inert = false;
      game.querySelector("canvas").focus();
    } else if (showsPortrait) {
      attachPortrait(true);
      prepareOutpost();
      return;
    } else {
      const readout = lcdStack(rows, false, registers);
      if (expanded) lcd.append(expandedRegisterTabs());
      if (expanded && expandedPane === "storage") {
        readout.classList.add("lcd-storage-rows");
        readout.setAttribute("role", "region");
        readout.setAttribute("aria-label", "Numbered storage registers");
        lcd.append(storageScroller(readout, closeExpandedDisplay));
      } else {
        lcd.append(readout);
      }
      if (expanded) {
        const credit = document.createElement("div");
        credit.className = "credit";
        const version = document.createElement("button");
        version.type = "button";
        version.className = "credit-title";
        const release = window.retroRPNBundleVersion ?? document.querySelector('meta[name="retrorpn-version"]').content;
        version.setAttribute("aria-label", `Settings, RetroRPN ${release}`);
        version.addEventListener("click", () => showSettings(true));
        const gear = document.createElement("span");
        gear.className = "settings-gear";
        gear.setAttribute("aria-hidden", "true");
        gear.textContent = "⚙︎";
        const title = document.createElement("span");
        title.className = "credit-brand";
        const number = document.createElement("small");
        number.textContent = release;
        title.append("RetroRPN", number);
        version.append(gear, title);
        const author = document.createElement("span");
        author.className = "credit-name";
        author.textContent = "Ashley Feniello";
        credit.append(version, author);
        lcd.append(credit);
        attachPortrait();
      }
    }
  }
  if (showsSettings) {
    lcd.querySelectorAll(".setting-value").forEach((value, index) => {
      value.textContent = DISPLAY_SETTINGS[index].value();
    });
    for (const cell of lcd.querySelectorAll(".contrast-preview .cell")) {
      syncGlyph(cell, cell.dataset.digit, false, inactiveSegmentOpacity());
    }
  } else if (!showsPortrait && !showsOutpost) {
    syncRows(lcd, rows, false, registers);
  }
}

let cachedPortraitLevels;
function portraitLevels() {
  if (cachedPortraitLevels) return cachedPortraitLevels;
  const raw = atob(window.FACE_PORTRAIT);
  const levels = new Uint8Array(80 * 80);
  for (let i = 0; i < levels.length; i += 1) {
    const shift = (3 - (i % 4)) * 2;
    levels[i] = (raw.charCodeAt(i >> 2) >> shift) & 3;
  }
  cachedPortraitLevels = levels;
  return levels;
}

// '#' is bubble ink, '+' is lettering, and '.' leaves the portrait visible.
const PORTRAIT_SPEECH = [
  "...........#########################...",
  ".........#############################.",
  "........###############################",
  "........###+##+###############+######+#",
  "........###+##+###############+######+#",
  "........###+##+##++##+###+##+++#+##+#+#",
  "......#####++++#+##+#+#+#+#+##+#+##+#+#",
  "....#######+##+#+##+#+#+#+#+##+#+##+#+#",
  "###########+##+#+##+#+#+#+#+##+##+++###",
  "...########+##+##++###+#+###+++####+#+#",
  "......##########################+++####",
  "........###############################",
  "........###############################",
  ".........#############################.",
  "...........#########################..."
];

const portraitBitmaps = new Map();
const pendingPortraits = new Set();

function portraitBitmap(pitch, led) {
  const key = `${pitch}:${led}`;
  if (portraitBitmaps.has(key)) return portraitBitmaps.get(key);
  const bitmap = document.createElement("canvas");
  bitmap.width = 100 * pitch;
  bitmap.height = 80 * pitch;
  const ctx = bitmap.getContext("2d");
  const side = Math.max(1, pitch - 1);
  const colors = led
    ? ["#391417", "#dc514a", "#702326", "#ff382e", "#301013"]
    : ["#697561", "#414839", "#171b15", "#171b15", "#747f6e"];
  const levels = portraitLevels();
  const paths = colors.map(() => new Path2D());
  for (let y = 0; y < 80; y++) {
    for (let x = 0; x < 100; x++) {
      const pixel = PORTRAIT_SPEECH[y - 46]?.[x - 57];
      const level = pixel === "#" ? 3 : pixel === "+" ? 4 : x < 80 ? levels[y * 80 + x] : 0;
      paths[level].rect(x * pitch, y * pitch, side, side);
    }
  }
  paths.forEach((path, index) => {
    ctx.fillStyle = colors[index];
    ctx.fill(path);
  });
  if (portraitBitmaps.size >= 8) portraitBitmaps.delete(portraitBitmaps.keys().next().value);
  portraitBitmaps.set(key, bitmap);
  return bitmap;
}

function portraitPitch(width, height) {
  return Math.max(1, Math.floor(Math.min(width * 0.96 / 100, height / 80)));
}

function prewarmPortrait(width, height) {
  const scale = window.devicePixelRatio || 1;
  const pitch = portraitPitch((width - 6) * scale, (height - 4) * scale);
  const led = usesLed;
  const key = `${pitch}:${led}`;
  if (portraitBitmaps.has(key) || pendingPortraits.has(key)) return;
  pendingPortraits.add(key);
  const prepare = () => {
    pendingPortraits.delete(key);
    portraitBitmap(pitch, led);
  };
  if (typeof requestIdleCallback === "function") requestIdleCallback(prepare, { timeout: 250 });
  else setTimeout(prepare, 0);
}

let portraitLayer;

function attachPortrait(visible = false) {
  if (!portraitLayer) {
    portraitLayer = document.createElement("div");
    portraitLayer.className = "portrait-layer";
    const canvas = document.createElement("canvas");
    canvas.className = "portrait";
    const howdy = document.createElement("button");
    howdy.type = "button";
    howdy.className = "portrait-howdy";
    howdy.setAttribute("aria-label", "Howdy! Play Outpost");
    howdy.onclick = () => { showsOutpost = true; render(); };
    portraitLayer.append(canvas, howdy);
  }
  portraitLayer.inert = !visible;
  lcd.append(portraitLayer);
  drawPortrait(portraitLayer.firstElementChild);
}

function drawPortrait(canvas) {
  const scale = window.devicePixelRatio || 1;
  const bounds = canvas.getBoundingClientRect();
  const width = Math.max(1, Math.round(bounds.right * scale) - Math.round(bounds.left * scale));
  const height = Math.max(1, Math.round(bounds.bottom * scale) - Math.round(bounds.top * scale));
  const paint = `${width}:${height}:${scale}:${usesLed}`;
  if (canvas.dataset.paint === paint) return;
  canvas.dataset.paint = paint;
  canvas.width = width;
  canvas.height = height;
  const pitch = portraitPitch(canvas.width, canvas.height);
  const bitmap = portraitBitmap(pitch, usesLed);
  const ox = Math.round((canvas.width - bitmap.width) / 2);
  const oy = Math.round((canvas.height - bitmap.height) / 2);
  const ctx = canvas.getContext("2d");
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(bitmap, ox, oy);
  const hotSpot = canvas.parentElement.querySelector(".portrait-howdy");
  if (hotSpot) {
    hotSpot.style.left = (canvas.offsetLeft + (ox + 56 * pitch) / scale) + "px";
    hotSpot.style.top = (canvas.offsetTop + (oy + 45 * pitch) / scale) + "px";
    hotSpot.style.width = (45 * pitch / scale) + "px";
    hotSpot.style.height = (17 * pitch / scale) + "px";
  }
}

function annunciatorNames() {
  const model = visibleCalculator().model;
  const armed = isUsingLiveCalculator() && liveMirrorFrame ? mirrorShift.armed : hArmed;
  const withG = isUsingLiveCalculator() && liveMirrorFrame ? mirrorShift.withG : hWithG;
  return [
    model.recMode ? "sym_rec" : "sym_rec_none",
    armed ? "sym_h" : "sym_h_none",
    model.fMode || withG ? "sym_g" : "sym_g_none",
    model.gMode ? "sym_f" : "sym_f_none",
    model.editing ? "sym_editing" : "sym_editing_none",
  ];
}

function hKeyCommand(mode, code, model, armed) {
  if (code !== H_KEY || !model.gMode || model.fMode || armed) return undefined;
  return (keyAssignments[assignmentKey(mode, code)] ?? defaultAssignments(mode, code)).F;
}

function hasLetterMacros(mode) {
  const config = pageConfig(mode);
  return (config.G || config.F) && KEYS.some(({ code }) =>
    (keyAssignments[assignmentKey(mode, code)] ?? defaultAssignments(mode, code)).Macro != null);
}

function activeShiftFace(mode, code, units, key) {
  const model = visibleCalculator().model;
  const armed = isUsingLiveCalculator() && liveMirrorFrame ? mirrorShift.armed : hArmed;
  const withG = isUsingLiveCalculator() && liveMirrorFrame ? mirrorShift.withG : hWithG;
  if (model.awaitingFixDigit) return { label: RetroRPN.fixChoiceLabel(code) ?? "", ink: "primary" };
  if (model.numberedMemoryAction) {
    return { label: RetroRPN.registerChoiceLabel(code, model.numberedMemoryAction) ?? "", ink: "primary" };
  }
  const { fMode, gMode, recMode } = model;
  if (!editableKey(code)) {
    const command = code === H_KEY && gMode && !fMode && !armed
      ? (keyAssignments[assignmentKey(mode, code)] ?? defaultAssignments(mode, code)).F : undefined;
    if (command != null) return { label: functionLegend(command), ink: "f" };
    const cue = code === 4 && gMode && !fMode && !armed && hasLetterMacros(mode) ? "iterate"
      : code === 9 && fMode && !gMode && recMode && !armed ? "stop"
      : "";
    return { label: key.querySelector(".title").textContent, ink: "shift", cue, rail: true };
  }

  const custom = keyAssignments[assignmentKey(mode, code)];
  const both = fMode && gMode;
  const factory = defaultAssignments(mode, code);
  const assignments = custom ?? factory;
  const slot = armed ? (withG ? "GH" : "H") : (fMode ? "G" : "F");
  const ink = slot === "G" || slot === "GH" ? "g" : slot === "F" ? "f" : "h";
  if (!armed && assignments.Macro != null) {
    const cue = both ? "iterate" : fMode ? "play" : recMode ? "stop" : "record";
    return { label: macroLetter(assignments.Macro), ink: "program", cue };
  }
  if (both && !armed) return { label: "", ink };
  const command = assignments[slot];
  if (mode === "Conversions" && !both && !armed && !custom && CONVERSIONS.some(([id]) => id === code)) {
    return { label: key.querySelector(slot === "G" ? ".f-lab" : ".g-lab").textContent, ink };
  }
  if (command != null) {
    const inverse = { 58: "sinh⁻¹", 59: "cosh⁻¹", 60: "tanh⁻¹" };
    const label = inverse[command] ?? (mode === "Financial" && !custom ? factoryLegend(mode, command) : functionLegend(command, assignments, {}, slot, units));
    return { label, ink, hold: assignedHold(code, slot, assignments) != null };
  }
  return { label: armed && !withG && !custom && mode === "Advanced" ? key.querySelector(".title")?.textContent ?? "ENTER" : "", ink };
}

function shiftFaceCue(cue) {
  const mark = { play: playTriangle, iterate: iterateMark, record: recordDot, stop: stopSquare }[cue]();
  mark.classList.add("active-macro-mark");
  return mark;
}

function renderShiftFaces() {
  const model = visibleCalculator().model;
  const active = shiftLabels && (model.fMode || model.gMode || (isUsingLiveCalculator() && liveMirrorFrame ? mirrorShift.armed : hArmed) ||
    model.awaitingFixDigit || model.numberedMemoryAction);
  const visible = keypadPages.find(page => page.mode === keypadMode);
  const pages = new Set(keypadTrack.querySelectorAll(".keypad.shift-faces"));
  if (active && visible) pages.add(visible.element);
  const units = active && visible ? keypadConversionUnits(visible.mode) : null;
  for (const element of pages) {
    const showing = active && element === visible?.element;
    element.classList.toggle("shift-faces", showing);
    for (const key of element.querySelectorAll("button.key")) {
      let caption = key.querySelector(".active-shift-face");
      if (!showing) {
        if (caption) caption.remove();
        if (key.dataset.unshiftedLabel !== undefined) {
          if (key.getAttribute("aria-label") === key.dataset.shiftedLabel) {
            key.setAttribute("aria-label", key.dataset.unshiftedLabel);
          }
          delete key.dataset.unshiftedLabel;
          delete key.dataset.shiftedLabel;
        }
        continue;
      }
      const code = Number(key.dataset.keyCode);
      const { label, ink, hold, cue = "", rail = false } = activeShiftFace(visible.mode, code, units, key);
      if (label === caption?.dataset.label && ink === caption.dataset.ink &&
          String(Boolean(hold)) === caption.dataset.hold && cue === caption.dataset.cue &&
          String(rail) === caption.dataset.rail) continue;
      if (!caption) {
        caption = document.createElement("span");
        caption.className = "active-shift-face";
        caption.setAttribute("aria-hidden", "true");
        key.querySelector(".key-face").append(caption);
      }
      caption.dataset.label = label;
      caption.dataset.ink = ink;
      caption.dataset.hold = String(Boolean(hold));
      caption.dataset.cue = cue;
      caption.dataset.rail = String(rail);
      const content = document.createElement("span");
      content.className = "active-shift-content";
      if (cue) content.append(shiftFaceCue(cue));
      if (!rail) {
        const glyph = document.createElement("span");
        setKeyLegend(glyph, label);
        content.append(glyph);
      }
      caption.replaceChildren(content);
      if (hold) {
        const dot = document.createElement("span");
        dot.className = "active-memory-dot";
        content.prepend(dot);
      }
      if (key.getAttribute("aria-label") !== key.dataset.shiftedLabel) {
        key.dataset.unshiftedLabel = key.getAttribute("aria-label");
      }
      key.dataset.shiftedLabel = label || `${KEYS.find(item => item.code === code)?.title ?? "Key"}, no shifted action`;
      key.setAttribute("aria-label", key.dataset.shiftedLabel);
    }
  }
}

function fitKeyFaces(root) {
  const widths = [...root.querySelectorAll(".active-shift-face")].map(face => {
    const content = face.firstElementChild;
    return [content, Math.min(1, face.clientWidth / Math.max(1, content.offsetWidth))];
  });
  const tapWidths = [...root.querySelectorAll(".custom-tap-label, .plain-hold-legend, .enter-exponent:not([hidden]), .enter-clear:not([hidden])")].map(label => {
    const key = label.closest(".key");
    let available = key.clientWidth * (key.classList.contains("has-plain-hold") ? 0.70 : 0.90);
    if (label.classList.contains("enter-exponent")) {
      const horizontal = key.classList.contains("custom-enter-tap") || key.closest(".keypad.advanced");
      available = horizontal ? key.clientWidth * 0.9 : key.clientHeight * 0.62;
    }
    if (label.classList.contains("enter-clear")) {
      if (label.textContent === "CLR") return [label, 1];
      available = key.clientWidth * 0.82;
    }
    if (label.classList.contains("plain-hold-legend")) available = key.clientHeight * 0.48;
    return [label, Math.min(1, available / Math.max(1, label.offsetWidth))];
  });
  for (const [content, scale] of widths) content.style.transform = `scaleX(${scale})`;
  for (const [label, scale] of tapWidths) label.style.setProperty("--tap-label-scale", scale);
}

function syncKeys() {
  const swiping = keypadPointer?.moved;
  for (const page of keypadPages) {
    for (const [key, button] of Object.entries(page.buttons)) {
      const code = Number(key);
      button.classList.toggle("down", !swiping && page.mode === keypadMode && (held.has(code) || flashed === code));
    }
  }
}

function clearHighlights() {
  flashed = null;
  clearTimeout(flashTimer);
  syncKeys();
}

function flash(code) {
  if (code === EXPONENT_KEY) code = 14;
  if (code >= ADVANCED_FUNCTION_BASE && code < H_KEY) code = ADVANCED_CODES[code - ADVANCED_FUNCTION_BASE] ?? H_KEY;
  flashed = code;
  syncKeys();
  clearTimeout(flashTimer);
  flashTimer = setTimeout(() => {
    if (flashed === code) clearHighlights();
  }, 450);
}

const STACK_LABELS = ["x", "y", "z", "t", "ST"];

function rollLegends() {
  return stackXOnTop ? { f: "R↑", g: "R↓" } : { f: "R↓", g: "R↑" };
}

function applyRollArrows() {
  const legends = rollLegends();
  const spec = KEYS.find((key) => key.code === 18);
  if (spec) {
    spec.f = legends.f;
    spec.g = legends.g;
  }
  F_FN[18] = [[legends.f, "f"]];
  G_FN[18] = [[legends.g, "g"]];
  if (!spec) return;
  for (const page of keypadPages) {
    if (keyAssignments[assignmentKey(page.mode, 18)]) continue;
    const button = page.buttons[18];
    const f = button.querySelector(".f-lab");
    const g = button.querySelector(".g-lab");
    if (f) f.textContent = legends.f;
    if (g) g.textContent = legends.g;
    button.setAttribute("aria-label", labelFor(spec, pageConfig(page.mode)));
  }
}

function flipStackOrder(event) {
  event.preventDefault();
  event.stopPropagation();
  stackXOnTop = !stackXOnTop;
  savePreference("stackXOnTop", stackXOnTop);
  updateAssignmentLegends();
  applyRollArrows();
  render();
}

function lcdStack(rows, ink, registers) {
  const wrap = document.createElement("div");
  wrap.className = "lcd-rows";
  for (let slot = 0; slot < rows; slot += 1) {
    const register = visualRegister(slot, rows);
    const row = document.createElement("div");
    row.className = "lcd-row";
    const digits = document.createElement("div");
    digits.className = "digits";
    const shownCalculator = visibleCalculator();
    const line = registers ? shownCalculator.registerReadout(registers[slot].value) : shownCalculator.readout(register);
    for (const cell of line) {
      const box = document.createElement("div");
      box.className = "cell";
      const glyph = document.createElement("img");
      glyph.className = "glyph";
      glyph.alt = "";
      glyph.src = glyphSource(cell.glyph, ink);
      box.append(glyph);
      if (cell.dot || (usesLed && !ink)) {
        const dot = document.createElement("img");
        dot.className = "dot";
        dot.alt = "";
        dot.src = faceSource(cell.dot ? "dot" : "dot_none", ink);
        box.append(dot);
      }
      digits.append(box);
    }
    if (rows > 1) {
      const label = document.createElement("div");
      label.className = "lcd-label";
      label.textContent = registers ? registers[slot].label : STACK_LABELS[register];
      if (registers) {
        row.setAttribute("role", "group");
      }
      else {
        label.setAttribute("role", "button");
        label.setAttribute("aria-label", "flip the stack");
        label.addEventListener("pointerdown", flipStackOrder);
      }
      row.append(label);
    }
    row.append(digits);
    if (!ink && (register === 0 || rows > 1)) {
      const marks = document.createElement("div");
      marks.className = "annunciators";
      if (!registers && register === 0) {
        for (const name of annunciatorNames()) {
          const image = document.createElement("img");
          image.alt = "";
          if (name.startsWith("sym_h")) image.className = "h-annunciator";
          image.src = faceSource(name);
          marks.append(image);
        }
      }
      row.append(marks);
    }
    wrap.append(row);
  }
  return wrap;
}

function fitReadout(readout) {
  const style = getComputedStyle(readout);
  const padX = (parseFloat(style.paddingLeft) || 0) + (parseFloat(style.paddingRight) || 0);
  const padY = (parseFloat(style.paddingTop) || 0) + (parseFloat(style.paddingBottom) || 0);
  const storage = readout.querySelector(".lcd-storage-panel");
  const railWidth = storage?.querySelector(".lcd-storage-controls").offsetWidth ?? 0;
  const width = Math.max(1, readout.clientWidth - padX - railWidth);
  const innerHeight = readout.clientHeight - padY;
  const labelWidth = Math.min(28, Math.max(16, width * 0.09));
  const rows = storage ? 6 : Math.max(1, readout.querySelectorAll(".lcd-row").length);
  let cellWidth = (width - labelWidth - 2) / DISPLAY_CELL_COUNT;
  if (innerHeight > 8) {
    const gap = storage ? 3 : 1;
    const cellFromHeight = ((innerHeight - (rows - 1) * gap) / rows) * (43 / 53);
    cellWidth = Math.min(cellWidth, cellFromHeight);
  }
  cellWidth = Math.max(1, cellWidth);
  readout.style.setProperty("--cell-w", cellWidth + "px");
  readout.style.setProperty("--digit-h", cellWidth * (53 / 43) + "px");
  readout.style.setProperty("--label-w", labelWidth + "px");
  readout.style.setProperty("--label-size", Math.min(13, Math.max(8, labelWidth * 0.46)) + "px");
}

const TVM_REGISTER_LABELS = ["N", "i%", "PV", "PMT", "FV"];

function registerEntries(pane, model) {
  if (pane === "storage") return model.numberedRegisters.map((value, index) => ({ label: String(index), value }));
  const stats = [
    ["n", "count"], ["Σx", "sumX"], ["Σx²", "sumXX"],
    ["Σy", "sumY"], ["Σy²", "sumYY"], ["Σxy", "sumXY"]
  ];
  if (pane === "tvm") return model.tvmRegisters.map((value, index) =>
    ({ label: TVM_REGISTER_LABELS[index], value }));
  if (pane === "stats") return stats.map(([label, key]) => ({ label, value: model.statistics[key] }));
  return null;
}

let statePane = "stack";

function renderState() {
  const model = visibleCalculator().model;
  const root = document.getElementById("state");
  const scroll = root.scrollTop;
  let card = root.querySelector(":scope > .state-card");
  if (!card) {
    card = document.createElement("section");
    card.className = "panel state-card";
    const tabs = document.createElement("div");
    tabs.className = "state-tabs";
    tabs.setAttribute("role", "tablist");
    for (const pane of [["stack", "Main"], ["stats", "Stats"], ["tvm", "TVM"], ["storage", "ST*"], ["macros", "Macros"]]) {
      const tab = document.createElement("button");
      tab.type = "button";
      tab.className = "state-tab";
      tab.dataset.pane = pane[0];
      tab.setAttribute("role", "tab");
      tab.textContent = pane[1];
      const select = () => {
        if (statePane === pane[0]) return;
        statePane = pane[0];
        renderState();
        censorAudience();
      };
      tab.addEventListener("pointerdown", (event) => {
        event.preventDefault();
        select();
      });
      tab.addEventListener("click", select);
      tabs.append(tab);
    }
    const body = document.createElement("div");
    body.className = "state-body";
    card.append(tabs, body);
    root.append(card);
  }
  for (const tab of card.querySelectorAll(".state-tab")) {
    tab.setAttribute("aria-selected", tab.dataset.pane === statePane ? "true" : "false");
  }
  const macroTab = card.querySelector('.state-tab[data-pane="macros"]');
  let live = macroTab.querySelector(".state-tab-live");
  if (model.recMode && !live) {
    live = document.createElement("span");
    live.className = "state-tab-live";
    live.setAttribute("aria-hidden", "true");
    macroTab.append(live);
  } else if (!model.recMode && live) {
    live.remove();
  }
  const body = card.querySelector(".state-body");
  const order = stackXOnTop ? "x" : "t";
  if (statePane !== "macros") {
    const registers = registerEntries(statePane, model);
    const rows = registers?.length ?? 5;
    let readout = body.querySelector(":scope > .stack-readout");
    if (!readout || body.dataset.pane !== statePane || (!registers && readout.dataset.order !== order)) {
      body.replaceChildren();
      body.dataset.pane = statePane;
      readout = document.createElement("div");
      readout.className = "stack-readout";
      readout.dataset.order = order;
      body.append(readout);
      const digits = lcdStack(rows, true, registers);
      if (statePane === "storage") {
        digits.classList.add("lcd-storage-rows");
        digits.setAttribute("role", "region");
        digits.setAttribute("aria-label", "Numbered storage registers");
        digits.tabIndex = 0;
        readout.append(storageScroller(digits));
      } else {
        readout.append(digits);
      }
      fitReadout(readout);
    }
    syncRows(readout, rows, true, registers);
  } else {
    const signature = model.programs.map((program) => program.join(",")).join("|")
      + (model.recMode ? ":" + model.progNum : "")
      + ":" + order;
    if (body.dataset.pane !== "macros" || body.dataset.signature !== signature) {
      body.replaceChildren();
      body.dataset.pane = "macros";
      body.dataset.signature = signature;
      const macros = document.createElement("div");
      macros.className = "macros";
      model.programs.forEach((program, index) => {
        const row = document.createElement("div");
        row.className = "macro";
        if (isUsingLiveCalculator() && liveMirrorFrame && model.recMode && model.progNum === index) row.dataset.liveRecording = "true";
        const title = document.createElement("div");
        title.className = "macro-name" + (model.recMode && model.progNum === index ? " live" : "");
        title.textContent = macroLetter(index);
        const keys = document.createElement("div");
        keys.className = "keys";
        if (program.length === 0) {
          const empty = document.createElement("span");
          empty.className = "empty";
          empty.textContent = "empty";
          keys.append(empty);
        } else {
          for (const token of foldCodes(program)) appendTokenChips(keys, token);
        }
        row.append(title, keys);
        macros.append(row);
      });
      body.append(macros);
      if (isUsingLiveCalculator() && liveMirrorFrame && model.recMode) {
        body.querySelector('[data-live-recording="true"] .keys')?.lastElementChild
          ?.scrollIntoView({ block: "nearest", inline: "nearest" });
        return;
      }
    }
  }
  root.scrollTop = scroll;
}

// f or g and the key after it are one function. The stored codes stay as pressed.
const F_FN = {
  0: [["a", "program"]],
  1: [["b", "program"]],
  2: [["c", "program"]],
  3: [["d", "program"]],
  5: [["yˣ", "f"]],
  6: [["eˣ", "f"]],
  7: [["10ˣ", "f"]],
  8: [["1/x", "f"]],
  10: [["ran", "f"]],
  11: [["sin", "f"]],
  12: [["cos", "f"]],
  13: [["tan", "f"]],
  14: [["Cx", "f"]],
  15: [["ST", "f"]],
  16: [["e", "f"]],
  17: [["x↔y", "f"]],
  18: [["R↓", "f"]],
};

const G_FN = {
  0: [["rec", "g"], ["a", "program"]],
  1: [["rec", "g"], ["b", "program"]],
  2: [["rec", "g"], ["c", "program"]],
  3: [["rec", "g"], ["d", "program"]],
  4: [["f", "f"]],
  5: [["√x", "g"]],
  6: [["ln", "g"]],
  7: [["log", "g"]],
  8: [["int", "g"]],
  10: [["|x|", "g"]],
  11: [["sin", "f"], ["⁻¹", "g"]],
  12: [["cos", "f"], ["⁻¹", "g"]],
  13: [["tan", "f"], ["⁻¹", "g"]],
  14: [["⌫", "g"]],
  15: [["RC", "g"]],
  16: [["π", "g"]],
  17: [["over", "g"]],
  18: [["R↑", "g"]],
};

function foldCodes(codes, factoryExamples = false) {
  const tokens = [];
  for (let i = 0; i < codes.length; i += 1) {
    const code = codes[i];
    // g then f holds f, so the key after it is the f function.
    // g then f then a letter iterates that macro. The arrow is the g-f key, then the letter.
    if (code === 9 && codes[i + 1] === 4 && codes[i + 2] !== 15 && F_FN[codes[i + 2]]) {
      const fn = F_FN[codes[i + 2]];
      tokens.push({
        codes: [code, codes[i + 1], codes[i + 2]],
        parts: fn,
        tight: fn.some((part) => part[0] === "⁻¹"),
        iterate: codes[i + 2] <= 3,
      });
      i += 2;
      continue;
    }
    // Examples retain their historical script notation. Present and execute
    // the current decimal shortcuts without reinterpreting saved macro codes.
    if (factoryExamples && (code === 4 || code === 9) && codes[i + 1] === 17) {
      const swap = code === 4;
      tokens.push({ codes: [swap ? 9 : 4, swap ? 217 : 237],
                    keys: [swap ? 9 : 4, 17],
                    parts: [[swap ? "x↔y" : "over", swap ? "g" : "f"]] });
      i++;
      continue;
    }
    if (code === 9 && (codes[i + 1] === 5 || codes[i + 1] === ADVANCED_FUNCTION_BASE + 4)) {
      const next = codes[++i];
      tokens.push({ codes: [code, next], parts: [[next === 5 ? "ˣ√y" : "√x", "g"]] });
      continue;
    }
    const table = code === 4 ? F_FN : code === 9 ? G_FN : null;
    if (table) {
      const fn = i + 1 < codes.length ? table[codes[i + 1]] : null;
      if (fn) {
        tokens.push({
          codes: [code, codes[i + 1]],
          parts: fn,
          tight: fn.some((part) => part[0] === "⁻¹"),
        });
        i += 1;
      }
      continue;
    }
    tokens.push({ codes: [code], parts: plainParts(code) });
  }
  return tokens;
}

function plainParts(code) {
  if (code === 217) return [["x↔y", "g"]];
  if (code === 237) return [["over", "f"]];
  if (FUNCTION_CATALOG.has(code) && (code >= 110 || code === 45)) return [[functionLegend(code), "h"]];
  if (code === 115) return [["None", "h"]];
  if (code >= 300 && code <= 385) return [[macroLetter(code % 30), "f"]];
  if (code >= CUSTOM_CONVERSION_BASE) return [[calc.model.customConversions[code - CUSTOM_CONVERSION_BASE]?.label ?? "conversion", "f"]];
  if (code === 4) return [["g", "f"]];
  if (code === 9) return [["f", "g"]];
  if (code === PERCENT_CHANGE_KEY) return [["Δ%", "h"]];
  if (code === GAMMA_KEY) return [["Γ(x)", "h"]];
  if (code === FIX_KEY) return [["FIX", "f"]];
  if (code === NUMBERED_STORE_KEY) return [["ST·", "f"]];
  if (code === NUMBERED_RECALL_KEY) return [["RC·", "g"]];
  if (code === AUTO_FORMAT_KEY) return [["ALL", "f"]];
  if (code >= CONVERSION_BASE && code < H_KEY) {
    const index = code - CONVERSION_BASE;
    const pair = CONVERSION_OPCODES[Math.floor(index / 2)];
    const useBlue = index < 2 ? index === 0 : index % 2 === 1;
    return [[pair[useBlue ? 2 : 1], useBlue ? "g" : "f"]];
  }
  const original = {4: "√x", 5: "|x|", 6: "log₂", 8: "FRAC", 12: "log1p", 13: "x²", 14: "expm1", 15: "SIGN", 28: "GCD", 29: "LCM", 30: "yCx"}[code - ADVANCED_FUNCTION_BASE];
  if (original) return [[original, "h"]];
  if (code === INVERSE_HYPERBOLIC_BASE - 1) return [["1/x", "h"]];
  const inverse = INVERSE_HYPERBOLIC[code - INVERSE_HYPERBOLIC_BASE];
  if (inverse) return [[inverse, "h"]];
  if (code >= ADVANCED_FUNCTION_BASE && code < H_KEY) {
    const key = ADVANCED_CODES[code - ADVANCED_FUNCTION_BASE];
    return [[key === 14 ? "CLR" : ADVANCED_KEYS.get(key), "h"]];
  }
  return [[KEY_LABELS[code] || String(code), "plain"]];
}

function functionChip(token, tag = "span") {
  const node = document.createElement(tag);
  node.type = tag === "button" ? "button" : undefined;
  const tones = new Set(token.parts.map((part) => part[1]));
  const plain = token.parts.length === 1 && tones.has("plain");
  node.className = "chip" + (plain ? "" : " fn") + (token.tight ? " tight" : "");
  if (plain) {
    node.textContent = token.parts[0][0];
    return node;
  }
  for (const [text, tone] of token.parts) {
    const part = document.createElement("span");
    part.className = "part " + tone;
    part.textContent = text;
    node.append(part);
  }
  return node;
}

// The iterate mark stands for g then f, and the letter is the key after it.
function appendTokenChips(parent, token, tag = "span", onClick, step) {
  const chips = token.iterate ? [iterateChip(tag), functionChip(token, tag)] : [functionChip(token, tag)];
  for (const chip of chips) {
    if (step !== undefined) chip.dataset.step = String(step);
    if (onClick) chip.addEventListener("click", onClick);
    parent.append(chip);
  }
}

function iterateChip(tag) {
  const node = document.createElement(tag);
  node.type = tag === "button" ? "button" : undefined;
  node.className = "chip mark";
  node.setAttribute("aria-label", "iterate");
  const mark = iterateMark();
  mark.classList.add("iterate");
  node.append(mark);
  return node;
}

let selected = null;
let personalKeypad = null;
const resumeCalculator = document.getElementById("resume-calculator");
const resumeCompact = document.getElementById("resume-compact");
resumeCalculator?.addEventListener("click", endPractice);
resumeCompact?.addEventListener("click", endPractice);

const stage = document.querySelector(".stage");
const panelButtons = document.querySelectorAll(".mobile-panels [data-panel]");
for (const button of panelButtons) {
  button.addEventListener("click", () => {
    stage.dataset.panel = button.dataset.panel;
    for (const item of panelButtons) item.setAttribute("aria-pressed", String(item === button));
    if (!document.documentElement.classList.contains("companion-calculator")) return;
    if (button.dataset.panel === "registers") {
      endPractice();
    } else {
      const problems = document.getElementById("problems");
      if (!problems.dataset.opened) {
        problems.dataset.opened = "true";
        const featured = problems.querySelector(".mobile-current");
        if (featured) problems.scrollTop = featured.getBoundingClientRect().top - problems.getBoundingClientRect().top;
      }
    }
  });
}

function endPractice() {
  if (!selected) return;
  stopPlay();
  if (!configurationBridge) calc.restore(personalSnapshot);
  selected = null;
  stepIndex = 0;
  if (!configurationBridge) hArmed = hWithG = false;
  const resumeKeypad = configurationBridge ? null : personalKeypad;
  if (resumeKeypad && KEYPAD_MODES.includes(resumeKeypad)) selectKeypadPage(resumeKeypad, null, false);
  else render();
  personalKeypad = null;
  syncProblems();
}
let stepIndex = 0;
let showingIndex = -1;
let playTimer = 0;
let chordTimer = 0;
let stepGeneration = 0;
let chordMark = null;

function renderProblems() {
  const root = document.getElementById("problems");
  root.replaceChildren();
  const picker = document.createElement("select");
  picker.className = "practice-picker";
  picker.setAttribute("aria-label", "Practice problem");
  const navigation = document.createElement("div");
  navigation.className = "practice-navigation";
  const previous = document.createElement("button");
  const next = document.createElement("button");
  for (const [button, direction, symbol, label] of [
    [previous, -1, "‹", "Previous problem"],
    [next, 1, "›", "Next problem"],
  ]) {
    button.type = "button";
    button.textContent = symbol;
    button.setAttribute("aria-label", label);
    button.addEventListener("click", () => {
      picker.selectedIndex = (picker.selectedIndex + direction + cards.length) % cards.length;
      changeProblem();
    });
  }
  navigation.append(previous, picker, next);
  root.append(navigation);
  const cards = [];
  for (const group of GROUPS) {
    const options = document.createElement("optgroup");
    options.label = group.title;
    picker.append(options);
    const section = document.createElement("section");
    section.className = "group";
    const heading = document.createElement("h2");
    heading.textContent = group.title;
    section.append(heading);
    for (const problem of group.problems) {
      const card = problemCard(problem);
      const option = new Option(problem.title, String(cards.length));
      options.append(option);
      cards.push(card);
      section.append(card);
    }
    root.append(section);
  }
  const showCurrent = () => {
    for (const [index, card] of cards.entries()) {
      card.classList.toggle("mobile-current", index === picker.selectedIndex);
    }
    root.scrollTop = 0;
  };
  function changeProblem() {
    if (selected && cards[picker.selectedIndex]?._problem !== selected) endPractice();
    showCurrent();
  }
  picker.addEventListener("change", changeProblem);
  const featured = cards.findIndex(card => card._problem.featured);
  if (featured >= 0) picker.selectedIndex = featured;
  showCurrent();
  if (featured >= 0 && getComputedStyle(navigation).display === "none") {
    const card = cards[featured];
    root.scrollTop = card.getBoundingClientRect().top - root.getBoundingClientRect().top;
  }
}

function problemCard(problem) {
  const card = document.createElement("article");
  card.className = "problem";
  card._problem = problem;
  const title = document.createElement("h3");
  title.textContent = problem.title;
  const expr = document.createElement("div");
  expr.className = "expr";
  if (problem.tex && window.katex) {
    try {
      katex.render(problem.tex, expr, { throwOnError: false, displayMode: true, trust: true, strict: "ignore" });
    } catch (error) {
      expr.textContent = problem.tex;
    }
  } else {
    expr.textContent = problem.tex || "";
  }
  card.append(title, expr);
  if (problem.page) {
    const keypad = document.createElement("span");
    keypad.className = "practice-keypad";
    keypad.textContent = problem.page;
    title.append(keypad);
  }
  if (problem.note) {
    const note = document.createElement("p");
    note.className = "note";
    for (const [index, text] of problem.note.split(/`([^`]+)`/).entries()) {
      if (index % 2 === 0) {
        note.append(text);
      } else {
        const key = document.createElement("kbd");
        key.textContent = text;
        note.append(key);
      }
    }
    card.append(note);
  }
  const answer = document.createElement("p");
  answer.className = "answer";
  answer.append("Result ");
  const strong = document.createElement("strong");
  strong.textContent = problem.answer;
  answer.append(strong);
  card.append(answer);

  const script = document.createElement("div");
  script.className = "script";
  const tokens = practiceTokens(problem);
  tokens.forEach((token, index) => {
    const onClick = () => {
      stopPlay();
      if (selected === problem && stepIndex === index + 1) {
        syncProblems();
        return;
      }
      choose(problem, true);
      const generation = stepGeneration;
      const run = async () => {
        while (stepIndex <= index) {
          if (generation !== stepGeneration) return;
          if (takeStep()) break;
          await visibleCalculator().whenIdle();
        }
        if (generation !== stepGeneration) return;
        render();
        syncProblems();
      };
      run();
    };
    appendTokenChips(script, token, "button", onClick, index);
  });
  card.append(script);

  const actions = document.createElement("div");
  actions.className = "actions";
  const play = document.createElement("button");
  play.type = "button";
  play.className = "primary";
  play.textContent = "Play";
  play.addEventListener("click", () => {
    if (playTimer && selected === problem) {
      stopPlay();
      render();
      syncProblems();
      return;
    }
    if (selected !== problem) choose(problem);
    if (stepIndex >= tokens.length || (!configurationBridge && stepIndex === 0)) {
      replaceCalc();
      stepIndex = 0;
      render();
    }
    startPlay();
  });
  const step = document.createElement("button");
  step.type = "button";
  step.textContent = "Step";
  step.addEventListener("click", () => {
    stopPlay();
    if (selected !== problem) choose(problem);
    if (stepIndex >= tokens.length) {
      syncProblems();
      return;
    }
    beginChord();
  });
  const reset = document.createElement("button");
  reset.type = "button";
  reset.textContent = "Reset";
  reset.addEventListener("click", () => {
    stopPlay();
    choose(problem, true);
    render();
    syncProblems();
  });
  actions.append(play, step, reset);
  card.append(actions);
  return card;
}

function syncProblems() {
  for (const card of document.querySelectorAll(".problem")) {
    const problem = card._problem;
    const on = problem === selected;
    if (!on && !card.classList.contains("selected")) continue;
    card.classList.toggle("selected", on);
    const current = showingIndex >= 0 ? showingIndex : stepIndex - 1;
    card.querySelectorAll(".script .chip").forEach((chip) => {
      chip.classList.toggle("now", on && Number(chip.dataset.step) === current);
    });
    const expr = card.querySelector(".expr");
    let focus;
    for (const node of expr.querySelectorAll(".katex-html [class]")) {
      for (const name of node.classList) {
        const match = /^at(\d+)$/.exec(name);
        if (!match) continue;
        const step = Number(match[1]);
        node.classList.toggle("done", on && stepIndex >= step);
        if (on && step === stepIndex && (!focus || node.offsetWidth < focus.offsetWidth)) focus = node;
      }
    }
    if (focus && expr.scrollWidth > expr.clientWidth && card.offsetWidth) {
      const bounds = expr.getBoundingClientRect();
      const term = focus.getBoundingClientRect();
      if (term.left < bounds.left) expr.scrollLeft += term.left - bounds.left;
      else if (term.right > bounds.right) {
        expr.scrollLeft += Math.min(term.right - bounds.right, term.left - bounds.left);
      }
    }
    const play = card.querySelector(".actions .primary");
    if (play) {
      play.textContent = playTimer && on ? "Stop" : "Play";
    }
  }
}

function choose(problem, restart = false) {
  if (selected === problem && !restart) return;
  if (!selected) personalKeypad = keypadMode;
  selected = problem;
  paintedLiveShift = "";
  stepIndex = 0;
  replaceCalc();
}

function codesFor(keys) {
  const codes = [];
  for (const character of keys) {
    const code = {
      0: 16, 1: 11, 2: 12, 3: 13, 4: 6, 5: 7, 6: 8, 7: 1, 8: 2, 9: 3,
      ".": 17, "±": 18, "+": 15, "-": 10, "×": 5, "÷": 0, f: 4, g: 9, E: 14, e: EXPONENT_KEY,
    }[character];
    codes.push(code);
  }
  return codes;
}

const practiceTokenCache = new WeakMap();

function practiceTokens(problem) {
  if (practiceTokenCache.has(problem)) return practiceTokenCache.get(problem);
  const tokens = problem.steps ? problem.steps.flatMap(step => {
    if (typeof step === "string") {
      return codesFor(step).map(code => ({ codes: [code], parts: plainParts(code) }));
    }
    const code = step.code ?? KEYPAD_DATA.layouts[problem.page][step.key]?.[step.shift];
    const tone = step.shift === "G" ? "f" : step.shift === "F" ? "g" : "h";
    const shiftKeys = { G: [4], F: [9], H: [H_KEY], GH: [4, H_KEY] }[step.shift] ?? [];
    return [{ codes: [...shiftKeys.map(() => null), step.conversion ? 0 : code], keys: [...shiftKeys, step.key],
              parts: [[step.label ?? factoryLegend(problem.page, code), tone]], conversion: step.conversion }];
  }) : foldCodes(codesFor(problem.keys), true);
  practiceTokenCache.set(problem, tokens);
  return tokens;
}

function pressPracticeCode(token, code, index) {
  if (configurationBridge) {
    const physical = token.keys?.[index] ?? code;
    const input = physical === EXPONENT_KEY ? 14 : physical;
    if (isUsingLiveCalculator()) sendMirrorKey(input, physical === EXPONENT_KEY);
    else {
      const shifts = { armed: hArmed, withG: hWithG };
      applyPhysicalKey(calc, keypadMode, physical, shifts, false,
        (config, reverse, key) => applyConfiguredConversion(key, config, reverse));
      hArmed = shifts.armed;
      hWithG = shifts.withG;
    }
    return;
  }
  // Shift-key flashes demonstrate the gesture. The final code runs the factory operation.
  if (code === null && token.keys?.length > 1) return;
  if (token.conversion) calc.pressConversion(token.conversion);
  else calc.press(Math.floor(code / 5), code % 5);
}

function takeStep() {
  if (!selected) return;
  const tokens = practiceTokens(selected);
  if (stepIndex >= tokens.length) return;
  const token = tokens[stepIndex];
  stepIndex += 1;
  token.codes.forEach((code, index) => pressPracticeCode(token, code, index));
  flash(token.keys?.at(-1) ?? token.codes.at(-1));
  const continuous = selected.continuous && stepIndex === tokens.length;
  if (continuous) playTimer = 1;
  return continuous;
}

function beginChord(done) {
  if (!selected) {
    if (done) done(false);
    return;
  }
  const tokens = practiceTokens(selected);
  if (stepIndex >= tokens.length) {
    if (done) done(false);
    return;
  }
  const token = tokens[stepIndex];
  const codes = token.codes;
  const continuous = selected.continuous && stepIndex === tokens.length - 1;
  const generation = stepGeneration;
  chordMark = configurationBridge ? null : {
    stepIndex,
    pastLength: calc.past.length,
    pastKeyLength: calc.pastKeys.length,
    state: structuredClone(calc.state),
  };
  showingIndex = stepIndex;
  let index = 0;
  const down = () => {
    if (generation !== stepGeneration) return;
    const code = codes[index];
    pressPracticeCode(token, code, index);
    const last = index === codes.length - 1;
    const proceed = () => {
      if (generation !== stepGeneration) return;
      if (last) {
        stepIndex += 1;
        showingIndex = -1;
        chordMark = null;
      }
      flash(token.keys?.[index] ?? code);
      render();
      syncProblems();
      const hold = codes.length > 1 && !last ? 280 : 200;
      chordTimer = setTimeout(up, hold);
    };
    if (continuous && last) {
      // The chord has committed, even though its repeat never becomes idle.
      playTimer = 1;
      proceed();
    } else {
      Promise.resolve(visibleCalculator().whenIdle()).then(proceed);
    }
  };
  const up = () => {
    if (generation !== stepGeneration) return;
    clearHighlights();
    index += 1;
    if (index < codes.length) {
      chordTimer = setTimeout(down, 220);
      return;
    }
    if (done && !continuous) done(true);
  };
  down();
}

function abortChord() {
  if (!chordMark) return;
  calc.past.length = chordMark.pastLength;
  calc.pastKeys.length = chordMark.pastKeyLength;
  calc.future = [];
  calc.futureKeys = [];
  calc.state = chordMark.state;
  calc.model = structuredClone(chordMark.state);
  stepIndex = chordMark.stepIndex;
  showingIndex = -1;
  chordMark = null;
}

function startPlay() {
  stopPlay();
  const generation = stepGeneration;
  playTimer = 1;
  syncProblems();
  const tick = () => {
    if (generation !== stepGeneration || !selected) return;
    const tokens = practiceTokens(selected);
    if (stepIndex >= tokens.length) {
      stopPlay();
      render();
      syncProblems();
      return;
    }
    beginChord(() => {
      if (generation !== stepGeneration) return;
      playTimer = setTimeout(tick, 160);
    });
  };
  tick();
}

function stopPlay() {
  calc.cancelRepeat();
  stepGeneration += 1;
  const wasPlaying = playTimer;
  clearTimeout(playTimer);
  clearTimeout(chordTimer);
  playTimer = 0;
  abortChord();
  showingIndex = -1;
  clearHighlights();
  if (wasPlaying) syncProblems();
}

function replaceCalc() {
  cancelCurrencyOperation();
  if (configurationBridge) {
    const page = selected?.page ?? "Classic";
    if (KEYPAD_MODES.includes(page)) selectKeypadPage(page, null, !liveMirrorEnabled, true);
    if (isUsingLiveCalculator()) sendMirrorKey(-5);
    else {
      hArmed = hWithG = false;
      applyResolvedKey(calc, ADVANCED_FUNCTION_BASE + 22);
    }
    return;
  }
  calc.cancelRepeat();
  calc.repeatArmed = false;
  const fresh = new RPNCalculator();
  calc.exponentPreview = null;
  calc.state = fresh.state;
  calc.model = fresh.model;
  calc.past = [];
  calc.future = [];
  calc.pastKeys = [];
  calc.futureKeys = [];
  calc.previousRecording = [];
  calc.replayedKey = null;
  calc.playDepth = 0;
  const page = selected?.page ?? "Classic";
  if (KEYPAD_MODES.includes(page) && keypadMode !== page) selectKeypadPage(page, null, false);
}

function assignedHold(code, shift, assignments) {
  if (!shift) {
    if (Object.hasOwn(assignments, "Hold")) return assignments.Hold === 115 ? null : assignments.Hold;
    return code === 14 ? 270 : null;
  }
  if (code !== 15 || (shift !== "G" && shift !== "F")) return null;
  if (assignments[shift] === 215) return NUMBERED_STORE_KEY;
  if (assignments[shift] === 235) return NUMBERED_RECALL_KEY;
  return null;
}

function holdCommand(code, model = visibleCalculator().model, armed = isUsingLiveCalculator() && liveMirrorFrame ? mirrorShift.armed : hArmed,
                     withG = isUsingLiveCalculator() && liveMirrorFrame ? mirrorShift.withG : hWithG) {
  if (!editableKey(code) || (model.fMode && model.gMode && !armed)) return null;
  const shift = armed ? (withG ? "GH" : "H") : model.fMode ? "G" : model.gMode ? "F" : null;
  const current = keyAssignments[assignmentKey(keypadMode, code)] ?? defaultAssignments(keypadMode, code);
  return assignedHold(code, shift, current);
}

function performHold(command, preview = false) {
  stopPlay();
  cancelCurrencyOperation();
  if (preview) calc.beginHoldCheckpoint();
  hArmed = hWithG = false;
  const reference = conversionReference(command);
  const config = reference && (configuredConversions[reference.key] ?? defaultConversionChoice(reference.key));
  if (config) return applyConfiguredConversion(reference.key, config, reference.reverse);
  calc.press(Math.floor(command / 5), command % 5);
  render();
}

function finishHoldPreview(cancelled) {
  if (cancelled) cancelCurrencyOperation();
  calc.finishHoldCheckpoint(cancelled);
  render();
}

const pendingCurrencyRefreshes = new WeakMap();
const currencyRetryAfter = new WeakMap();
let currencyOperation = 0;
const currencyStatus = document.createElement("div");
currencyStatus.className = "currency-status";
currencyStatus.setAttribute("role", "status");
currencyStatus.hidden = true;
watch.append(currencyStatus);

function showCurrencyStatus(message = "", loading = false) {
  currencyStatus.textContent = message;
  currencyStatus.hidden = !message;
  currencyStatus.classList.toggle("loading", loading);
}

function cancelCurrencyOperation() {
  currencyOperation++;
  showCurrencyStatus();
}

function refreshCurrency(code, config, onDemand = false) {
  if (config.category !== "Currency" || config.manual ||
      (config.rate != null && Date.now() - config.fetched < rateLifetime)) return null;
  const existing = pendingCurrencyRefreshes.get(config);
  if (existing) return existing;
  if (!onDemand && Date.now() < (currencyRetryAfter.get(config) ?? 0)) return null;
  const pending = currencyQuote(config.from.short, config.to.short).then(quote => {
    if (configuredConversions[code] !== config) return null;
    const updated = { ...config, ...quote };
    configuredConversions[code] = updated;
    saveConversions();
    updateConversionLegend(code);
    return updated;
  }).catch(() => {
    currencyRetryAfter.set(config, Date.now() + 15 * 60 * 1000);
    return null;
  }).finally(() => pendingCurrencyRefreshes.delete(config));
  pendingCurrencyRefreshes.set(config, pending);
  return pending;
}

const currencyWarmupStorage = "retrorpn.currencyWarmup";
let didWarmDefaultCurrencies = false;
try { didWarmDefaultCurrencies = localStorage.getItem(currencyWarmupStorage) === "1"; } catch {}

function warmDefaultCurrencies() {
  if (didWarmDefaultCurrencies) return;
  didWarmDefaultCurrencies = true;
  try { localStorage.setItem(currencyWarmupStorage, "1"); } catch {}
  for (const code of [12, 13]) {
    if (configuredConversions[code]) continue;
    const config = defaultConversionChoice(code);
    configuredConversions[code] = config;
    refreshCurrency(code, config);
  }
}

function refreshRecentlyUsedCurrencies() {
  if (document.visibilityState !== "visible") return;
  warmDefaultCurrencies();
  for (const [code, config] of Object.entries(configuredConversions)) {
    if (Date.now() - config.lastUsed < rateLifetime) refreshCurrency(Number(code), config);
  }
}

function applyConfiguredConversion(code, config, reverse = calc.model.gMode) {
  const execute = choice => {
    calc.pressConversion(conversionRecipe(choice, reverse));
    render();
  };
  if (config.category !== "Currency" || config.manual) return execute(config);
  config.lastUsed = Date.now();
  configuredConversions[code] = config;
  saveConversions();
  const pending = refreshCurrency(code, config, true);
  if (!pending) return execute(config);

  const operation = currencyOperation;
  const calculator = calc;
  const model = calc.model;
  showCurrencyStatus("Fetching rate…", true);
  pending.then(updated => {
    if (operation !== currencyOperation) return;
    if (calculator !== calc || model !== calc.model) {
      showCurrencyStatus();
      return;
    }
    if (updated) {
      showCurrencyStatus();
      execute(updated);
    } else {
      showCurrencyStatus("Rate unavailable");
    }
  });
}

let paintedLiveShift = "";
let mirrorReplayBlocked = false;
let mirrorInputKeypad = null;

function paintLiveCalculation() {
  if (!isUsingLiveCalculator()) return;
  scheduleLiveCheckpoint();
  const model = mirrorCalculator.model;
  const shift = [keypadMode, model.fMode, model.gMode, mirrorShift.armed, mirrorShift.withG,
    model.recMode, model.awaitingFixDigit, model.numberedMemoryAction].join("/");
  if (paintedLiveShift !== shift) {
    paintedLiveShift = shift;
    renderShiftFaces();
  }
  if (model.recMode) statePane = "macros";
  renderLcd();
  renderState();
  censorAudience();
}

function applyMirrorConversion(config, reverse, key) {
  if (config.category === "Currency" && !config.manual &&
      (!Number.isFinite(config.rate) || Date.now() - (config.fetched ?? 0) >= rateLifetime)) {
    configuredConversions[key] ??= config;
    if (!pendingCurrencyRefreshes.has(config)) {
      refreshCurrency(key, config, true)?.then(updated => {
        if (!updated || !liveMirrorFrame || !pendingMirrorInputs.length) return;
        replayMirrorInputs();
        paintLiveCalculation();
      });
    }
    return false;
  }
  mirrorCalculator.pressConversion(conversionRecipe(config, reverse));
  return true;
}

function applyMirrorInput(input) {
  const { code, held, keypad, randomValues } = input;
  input.expectedStored = undefined;
  input.changedStorage = false;
  if (code === -3) {
    mirrorInputKeypad = keypad;
    mirrorShift.armed = mirrorShift.withG = false;
    const page = pageConfig(keypad);
    if ((!page.G && mirrorCalculator.model.fMode) || (!page.F && mirrorCalculator.model.gMode)) {
      mirrorCalculator.resetKeypadShifts();
    }
    input.expectedStored = mirrorCalculator.model.stored;
    return true;
  }
  if (mirrorInputKeypad !== keypad) return false;
  if (code === -5) {
    mirrorShift.armed = mirrorShift.withG = false;
    applyResolvedKey(mirrorCalculator, ADVANCED_FUNCTION_BASE + 22);
    return true;
  }
  if (code === -4) {
    mirrorCalculator.pushStopwatchResult(input.stopwatchSeconds);
    return true;
  }
  const beforeShift = { ...mirrorShift };
  const beforeStored = mirrorCalculator.model.stored;
  let draw = 0;
  mirrorCalculator.randomSource = () => {
    const index = draw++;
    return randomValues[index] ?? (randomValues[index] = Math.random());
  };
  let applied;
  if (code === -1 || code === -2) {
    applied = code === -1 ? mirrorCalculator.undo() : mirrorCalculator.redo();
  } else if (held) {
    const model = mirrorCalculator.model;
    const command = model.awaitingFixDigit || model.numberedMemoryAction
      ? null : holdCommand(code, model, mirrorShift.armed, mirrorShift.withG);
    applied = command == null || applyResolvedKey(mirrorCalculator, command, applyMirrorConversion);
    if (command != null && applied) mirrorShift.armed = mirrorShift.withG = false;
  } else {
    applied = applyPhysicalKey(mirrorCalculator, keypad, code, mirrorShift, false, applyMirrorConversion);
  }
  if (applied === false) {
    Object.assign(mirrorShift, beforeShift);
  } else {
    input.expectedStored = mirrorCalculator.model.stored;
    input.changedStorage = !Object.is(beforeStored, input.expectedStored);
  }
  return applied !== false;
}

function replayMirrorInputs() {
  const { model, hArmed, hWithG, undo, redo } = liveMirrorFrame;
  const withPrograms = state => ({
    ...state,
    fullscreen: false,
    programs: personalSnapshot.programs.map((program, index) =>
      index === state.progNum ? state.programs[index] : program)
  });
  replayingMirrorInputs = true;
  try {
    mirrorCalculator.restore(withPrograms(model));
    if (undo) mirrorCalculator.past.push(withPrograms(undo));
    if (redo) mirrorCalculator.future.push(withPrograms(redo));
    mirrorCalculator.angleUnit = calc.angleUnit;
    mirrorInputKeypad = liveMirrorFrame.keypad;
    mirrorShift.armed = hArmed ?? false;
    mirrorShift.withG = hWithG ?? false;
    mirrorReplayBlocked = !mirrorPredictionReady || pendingMirrorInputs.some(input => !applyMirrorInput(input));
  } finally {
    replayingMirrorInputs = false;
  }
}

function sendMirrorKey(code, held = false, previousKeypad, stopwatchSeconds) {
  if (!isUsingLiveCalculator() || !liveMirrorFrame || !configurationBridge) return;
  const sequence = ++mirrorInputSequence;
  if (mirrorPredictionReady || code === -4) {
    const input = { sequence, code, held, keypad: keypadMode, previousKeypad, stopwatchSeconds, sentAt: Date.now(),
      watchRevision: liveMirrorFrame.watchRevision, randomValues: [] };
    pendingMirrorInputs.push(input);
    if (!mirrorReplayBlocked) {
      replayingMirrorInputs = true;
      try { mirrorReplayBlocked = !applyMirrorInput(input); }
      finally { replayingMirrorInputs = false; }
    }
    paintLiveCalculation();
  }
  publishLiveSyncStatus("pending");
  transmitMirrorInputs({ sequence, code, held });
}

function transmitMirrorInputs(fallback) {
  const swipe = pendingMirrorInputs.findIndex(input => input.code === -3);
  const batch = swipe === -1 ? pendingMirrorInputs : pendingMirrorInputs.slice(0, swipe + 1);
  const latest = batch.at(-1) ?? fallback;
  if (!latest) return;
  const pending = batch.map(({ sequence, code, held, keypad, previousKeypad, watchRevision, randomValues, stopwatchSeconds }) =>
    ({ sequence, code, held, keypad, previousKeypad, watchRevision, randomValues: randomValues ?? [], stopwatchSeconds }));
  configurationBridge.postMessage({
    _liveKey: String(latest.code), _held: String(latest.held), _inputSequence: String(latest.sequence),
    _pendingKeys: JSON.stringify(pending)
  })?.catch?.(() => {});
}

window.rejectRetroRPNLiveInput = function (sequence) {
  if (!sequence) {
    if (liveMirrorEnabled && liveMirrorFrame && !offlineBaseline && pendingMirrorInputs.length) {
      preserveLiveCalculation();
      render();
    }
    mirrorPredictionReady = false;
    pendingMirrorFrame = null;
    pendingMirrorInputs = [];
    publishLiveSyncStatus("waiting");
  } else {
    pendingMirrorInputs = pendingMirrorInputs.filter(input => input.sequence !== sequence);
  }
  if (!liveMirrorFrame) return;
  replayMirrorInputs();
  paintLiveCalculation();
};

function userPress(code) {
  if (isUsingLiveCalculator()) {
    if (code === EXPONENT_KEY) sendMirrorKey(14, true);
    else if ((code >= 0 && code <= 18) || code === H_KEY) sendMirrorKey(code);
    return;
  }
  if (stopwatchStarted !== null) { stopStopwatch(); return; }
  stopwatchElapsed = null;
  cancelCurrencyOperation();
  if (code === H_KEY && (!isAdvanced() || calc.model.fullscreen)) return;
  stopPlay();
  const shiftState = { armed: hArmed, withG: hWithG };
  let conversion;
  applyPhysicalKey(calc, keypadMode, code, shiftState, selected !== null, (config, reverse, key) => {
    conversion = { config, reverse, key };
    return true;
  });
  hArmed = shiftState.armed;
  hWithG = shiftState.withG;
  if (conversion) return applyConfiguredConversion(conversion.key, conversion.config, conversion.reverse);
  render();
}

function applyResolvedKey(calculator, command, convert) {
  const reference = conversionReference(command);
  const config = reference && (configuredConversions[reference.key] ?? defaultConversionChoice(reference.key));
  if (config) return convert(config, reference.reverse, reference.key);
  calculator.press(Math.floor(command / 5), command % 5);
  return true;
}

function applyPhysicalKey(calc, keypad, code, shiftState, practicing, convert) {
  if (code === H_KEY && !pageConfig(keypad).H) return;
  if (calc.model.awaitingFixDigit && !calc.model.fullscreen) {
    if (RetroRPN.fixChoiceLabel(code) !== null) {
      calc.press(Math.floor(code / 5), code % 5);
    }
    return;
  }
  if (!calc.model.fullscreen && RetroRPN.awaitingNumberedRegister(calc.model)) {
    if (RetroRPN.registerChoiceLabel(code) !== null) {
      calc.press(Math.floor(code / 5), code % 5);
    }
    return;
  }
  const shift = shiftForKey(code);
  if (!calc.model.fullscreen && shift && !pageConfig(keypad)[shift]) return;
  const tap = !practicing && !calc.model.fullscreen && !shiftState.armed && !calc.model.fMode && !calc.model.gMode && !calc.model.numberedMemoryAction
    ? keyAssignments[assignmentKey(keypad, code)]?.Tap : undefined;
  if (tap != null) return applyResolvedKey(calc, tap, convert);
  const hCommand = hKeyCommand(keypad, code, calc.model, shiftState.armed);
  if (hCommand != null) {
    shiftState.armed = shiftState.withG = false;
    return applyResolvedKey(calc, hCommand, convert);
  }
  if (code === H_KEY) {
    if (calc.model.fMode && calc.model.gMode) return;
    if (shiftState.armed) {
      const keepG = shiftState.withG && !calc.model.fMode;
      shiftState.armed = shiftState.withG = false;
      if (keepG) calc.press(0, 4);
    } else {
      shiftState.armed = true;
      shiftState.withG = calc.model.fMode;
    }
    return;
  }
  if (shiftState.armed && code === 4) {
    shiftState.withG = !shiftState.withG;
    if (!shiftState.withG && calc.model.fMode) calc.press(0, 4);
    return;
  }
  if (shiftState.armed && code === 9) {
    shiftState.armed = shiftState.withG = false;
    calc.press(1, 4);
    return;
  }
  if (!calc.model.fullscreen && code === 4 && calc.model.gMode && !calc.model.fMode && !hasLetterMacros(keypad)) {
    // Record a standalone G selection so playback does not depend on the keypad.
    calc.press(50, 4);
    return;
  }
  if (!calc.model.fullscreen && calc.model.fMode && calc.model.gMode && !shiftState.armed && editableKey(code)) {
    const key = keyAssignments[assignmentKey(keypad, code)] ?? defaultAssignments(keypad, code);
    const command = key.Macro == null ? 115 : 360 + key.Macro;
    calc.press(Math.floor(command / 5), command % 5);
    return;
  }
  const custom = keyAssignments[assignmentKey(keypad, code)];
  if (!calc.model.fullscreen && custom && ((shiftState.armed && code !== H_KEY) || calc.model.fMode || calc.model.gMode)) {
    const slot = shiftState.armed ? (shiftState.withG ? "GH" : "H") : calc.model.fMode ? "G" : "F";
    let command = !shiftState.armed && custom.Macro != null ?
      (calc.model.fMode ? 300 : 330) + custom.Macro : assignmentCommand(custom, slot) ?? 115;
    shiftState.armed = shiftState.withG = false;
    const reference = conversionReference(command);
    if (reference) {
      const config = configuredConversions[reference.key] ?? defaultConversionChoice(reference.key);
      if (config) return convert(config, reference.reverse, reference.key);
      command = 115;
    }
    calc.press(Math.floor(command / 5), command % 5);
    return;
  }
  if (!calc.model.fullscreen && keypad === "Conversions" && calc.model.fMode !== calc.model.gMode) {
    if (code === PERCENT_KEY) {
      const command = calc.model.fMode ? PERCENT_CHANGE_KEY : ADVANCED_FUNCTION_BASE + 24;
      calc.press(Math.floor(command / 5), command % 5);
      return;
    }
    const index = CONVERSIONS.findIndex(([key]) => key === code);
    if (index >= 0) {
      const config = configuredConversions[code] ?? defaultConversionChoice(code);
      if (config) return convert(config, calc.model.gMode, code);
      // Temperature displays metric first while keeping saved macro opcodes stable.
      const useSecondOpcode = code === 5 ? calc.model.fMode : calc.model.gMode;
      const opcodeIndex = code === CUPS_KEY ? CUP_OPCODE_INDEX : index;
      code = CONVERSION_BASE + opcodeIndex * 2 + Number(useSecondOpcode);
    }
  }
  if (practicing && !calc.model.fullscreen && code === 17 && !shiftState.armed && calc.model.fMode !== calc.model.gMode) {
    code = defaultAssignments("Classic", code)[calc.model.fMode ? "G" : "F"];
  }
  if (!calc.model.fullscreen && !practicing && editableKey(code) && code !== H_KEY && !shiftState.armed) {
    const factory = defaultAssignments(keypad, code);
    if (factory.Macro != null && (calc.model.fMode || calc.model.gMode)) {
      code = (calc.model.fMode ? 300 : 330) + factory.Macro;
    } else if (calc.model.fMode !== calc.model.gMode) {
      code = factory[calc.model.fMode ? "G" : "F"] ?? (keypad === "Financial" || keypad.startsWith("custom-") ? 115 : code);
    }
  }
  if (shiftState.armed) {
    code = defaultAssignments(keypad, code)[shiftState.withG ? "GH" : "H"] ?? (shiftState.withG || keypad !== "Advanced" ? 115 : code);
    shiftState.armed = shiftState.withG = false;
  }
  calc.press(Math.floor(code / 5), code % 5);
}

function undoOne() {
  if (isUsingLiveCalculator()) return sendMirrorKey(-1);
  scheduleCompanionConfiguration();
  if (stopwatchStarted !== null) return;
  stopwatchElapsed = null;
  cancelCurrencyOperation();
  stopPlay();
  if (!calc.undo()) return;
  if (calc.replayedKey != null) flash(calc.replayedKey);
  render();
}

function redoOne() {
  if (isUsingLiveCalculator()) return sendMirrorKey(-2);
  scheduleCompanionConfiguration();
  if (stopwatchStarted !== null) return;
  stopwatchElapsed = null;
  cancelCurrencyOperation();
  stopPlay();
  if (!calc.redo()) return;
  if (calc.replayedKey != null) flash(calc.replayedKey);
  render();
}

let rememberedCalculatorState = null;

function rememberCalculatorState() {
  if ((selected !== null && !configurationBridge) || calc.exponentPreview || calc.holdCheckpoint) return;
  const encoded = JSON.stringify(calc.model, (_, value) =>
    typeof value === "number" && !Number.isFinite(value) ? { nonFinite: String(value) } : value);
  if (encoded === rememberedCalculatorState) return;
  rememberedCalculatorState = encoded;
  if (personalSnapshot.recMode !== calc.model.recMode) scheduleCompanionConfiguration();
  personalSnapshot = calc.model;
  saveCalculatorState();
}

function censorSpan(digits) {
  const cells = [...digits.querySelectorAll(":scope > .cell")].filter(cell => {
    const glyph = cell.querySelector(".glyph");
    return glyph && !glyph.hidden;
  });
  if (!cells.length) return null;
  const origin = digits.getBoundingClientRect();
  const first = cells[0].getBoundingClientRect();
  const last = cells.at(-1).getBoundingClientRect();
  if (first.width < 1 || first.height < 1) return null;
  const extend = 1;
  const pad = first.width * 0.16;
  const left = Math.max(0, first.left - origin.left - pad);
  const right = Math.min(digits.clientWidth, last.right - origin.left + pad);
  const top = first.top - origin.top - extend;
  const height = first.height + extend * 2;
  return { left, top, width: Math.max(1, right - left), height: Math.max(1, height), cellWidth: first.width, cells };
}

function paintMosaic(canvas, digits, span) {
  const width = Math.round(span.width);
  const height = Math.round(span.height);
  if (width < 2 || height < 2) return false;
  const sample = document.createElement("canvas");
  sample.width = width;
  sample.height = height;
  const source = sample.getContext("2d");
  const led = Boolean(digits.closest(".lcd")?.classList.contains("led-display"));
  source.fillStyle = led ? "#301013" : "#74806e";
  source.fillRect(0, 0, width, height);
  const origin = digits.getBoundingClientRect();
  for (const cell of span.cells) {
    for (const image of cell.querySelectorAll("img")) {
      if (image.classList.contains("ghost-glyph") || image.hidden || !image.complete || !image.naturalWidth) continue;
      if ((Number(image.style.opacity || 1) || 1) < 0.9) continue;
      const box = image.getBoundingClientRect();
      source.globalAlpha = 1;
      source.drawImage(image, box.left - origin.left - span.left, box.top - origin.top - span.top, box.width, box.height);
    }
  }
  const rows = 4;
  const block = height / rows;
  const columns = Math.max(rows, Math.round(width / block));
  const swatch = document.createElement("canvas");
  swatch.width = columns;
  swatch.height = rows;
  const swatchContext = swatch.getContext("2d");
  swatchContext.imageSmoothingEnabled = true;
  swatchContext.drawImage(sample, 0, 0, columns, rows);
  const scale = window.devicePixelRatio || 1;
  canvas.width = Math.round(width * scale);
  canvas.height = Math.round(height * scale);
  canvas.style.width = width + "px";
  canvas.style.height = height + "px";
  const context = canvas.getContext("2d");
  context.setTransform(scale, 0, 0, scale, 0, 0);
  context.imageSmoothingEnabled = false;
  context.clearRect(0, 0, width, height);
  context.drawImage(swatch, 0, 0, width, height);
  context.fillStyle = led ? "rgba(48, 16, 19, 0.22)" : "rgba(116, 128, 110, 0.22)";
  context.fillRect(0, 0, width, height);
  return true;
}

function censorAudience() {
  for (const row of document.querySelectorAll("#watch .lcd-row, #state .lcd-row")) {
    const digits = row.querySelector(":scope > .digits");
    if (!digits) continue;
    const span = showingSomeone && row.dataset.word ? censorSpan(digits) : null;
    let mosaic = digits.querySelector(":scope > .censor-mosaic");
    if (!span) {
      mosaic?.remove();
      continue;
    }
    if (!mosaic) {
      mosaic = document.createElement("div");
      mosaic.className = "censor-mosaic";
      mosaic.setAttribute("aria-hidden", "true");
      mosaic.append(document.createElement("canvas"));
      digits.append(mosaic);
    }
    mosaic.style.left = span.left + "px";
    mosaic.style.top = span.top + "px";
    mosaic.style.width = span.width + "px";
    mosaic.style.height = span.height + "px";
    const canvas = mosaic.firstElementChild;
    if (!paintMosaic(canvas, digits, span) && !mosaic.dataset.retry) {
      mosaic.dataset.retry = "1";
      requestAnimationFrame(() => censorAudience());
    }
    const label = row.getAttribute("aria-label");
    if (label) row.setAttribute("aria-label", label.split(" ")[0]);
  }

}

// The standalone browser has no native Watch Connectivity bridge.
function hasAssignedConversion(assignment) {
  return Object.entries(assignment).some(([slot, code]) => slot !== "Macro" && conversionReference(code));
}

function sendCompanionConfiguration() {
  const conversions = {};
  for (const [id, choice] of Object.entries(configuredConversions)) {
    const { fetched, lastUsed, date, ...settings } = choice;
    settings.manual = !!settings.manual;
    if (!settings.swapped) delete settings.swapped;
    if (settings.category === "Currency" && !settings.manual) {
      const factory = defaultConversionChoice(Number(id));
      if (!settings.swapped && settings.from?.short === factory?.from?.short && settings.to?.short === factory?.to?.short) continue;
      delete settings.rate;
    }
    conversions[id] = settings;
  }
  const assignments = Object.fromEntries(Object.entries(keyAssignments).filter(([, entry]) => hasAssignedConversion(entry)));
  const fields = {
    layout: { pages: pageConfigs, assignments, conversions },
    usesLed, contrast: displayContrast, angleUnit: calc.angleUnit, stackXOnTop, leftHanded, shiftLabels
  };
  for (const [key, entry] of Object.entries(keyAssignments)) {
    if (!hasAssignedConversion(entry)) fields[`key.${key}`] = entry;
  }
  if (personalSnapshot.recMode) return;
  personalSnapshot.programs.forEach((program, index) => { fields[`macro.${index}`] = program; });
  const wire = Object.fromEntries(Object.entries(fields).map(([key, value]) => [key, JSON.stringify(value)]));
  const encoded = JSON.stringify(wire);
  if (encoded !== lastSyncedConfiguration) {
    if (!lastSyncedConfiguration) {
      wire._initial = "true";
      if (stopwatchUnlocked) wire._stopwatchUnlocked = "true";
    }
    lastSyncedConfiguration = encoded;
    configurationBridge.postMessage(wire);
  }
}

window.applyRetroRPNConfiguration = function (fields) {
  const { stopwatchUnlocked: unlocked, ...setup } = fields;
  if (unlocked === "true") unlockStopwatch();
  if (Object.keys(setup).length) {
    Object.assign(incomingConfiguration, setup);
    scheduleCompanionConfiguration();
  }
};

function preserveLiveCalculation() {
  // Capture the last acknowledged Watch frame and the phone's visible result as
  // a pair, before changing modes or clearing the pending input sequence.
  const snapshot = { ...mirrorCalculator.model, fullscreen: mirrorDisplayExpanded };
  const baseline = calculationSignature(liveMirrorFrame);
  saveOfflineBaseline(baseline);
  if (selected && !configurationBridge) {
    personalSnapshot = snapshot;
    personalKeypad = liveMirrorFrame.keypad;
  } else {
    calc.restore(snapshot);
    calc.past = mirrorCalculator.past.slice();
    calc.future = mirrorCalculator.future.slice();
    calc.pastKeys = mirrorCalculator.pastKeys.slice();
    calc.futureKeys = mirrorCalculator.futureKeys.slice();
    hArmed = mirrorShift.armed;
    hWithG = mirrorShift.withG;
    personalSnapshot = calc.model;
  }
  saveCalculatorState();
}

// Use a separate model so watching a calculation never edits the phone’s own stack or tape.
window.setRetroRPNLiveMirror = function (enabled, preserveCalculation = false) {
  if (liveMirrorEnabled === enabled) return;
  if (enabled) {
    keypadBeforeMirror = personalKeypad ?? keypadMode;
    mirrorDisplayExpanded = resumingLiveCalculator && calc.model.fullscreen;
    resumingLiveCalculator = false;
  } else {
    if (preserveCalculation && liveMirrorFrame && !offlineBaseline) {
      preserveLiveCalculation();
      resumingLiveCalculator = true;
    } else if (!offlineBaseline && KEYPAD_MODES.includes(keypadBeforeMirror)) {
      if (selected) personalKeypad = keypadBeforeMirror;
      else keypadMode = keypadBeforeMirror;
    }
    offlineWatchFrame = pendingCalculationCopy = null;
    setCalculationConflict(false);
    cancelAnimationFrame(mirrorRender);
    mirrorRender = 0;
    pendingMirrorFrame = liveMirrorFrame = null;
    pendingMirrorInputs = [];
    mirrorPredictionReady = false;
    paintedLiveShift = "";
    mirrorCalculator.cancelRepeat();
    mirrorDisplayExpanded = false;
  }
  liveMirrorEnabled = enabled;
  lastLiveFrameAt = lastLiveProbeAt = Date.now();
  publishLiveSyncStatus("waiting");
  if (!selected) showsSettings = showsPortrait = showsOutpost = false;
  render();
};

// Encoder key order can change even when the Watch calculation is identical.
function liveCalculationSignature(model) {
  const { programs, fullscreen, ...calculation } = model;
  return JSON.stringify(calculation, (_, value) => {
    if (typeof value === "number" && !Number.isFinite(value)) return String(value);
    if (value && typeof value === "object" && !Array.isArray(value)) {
      return Object.fromEntries(Object.keys(value).sort().map(key => [key, value[key]]));
    }
    return value;
  });
}

function activeRecording(model) {
  if (!model?.recMode) return [false, 0, []];
  const slot = model.progNum || 0;
  return [true, slot, model.programs?.[slot] ?? []];
}

function calculationSignature(frame) {
  return JSON.stringify([frame.keypad, Boolean(frame.hArmed), Boolean(frame.hWithG),
    activeRecording(frame.model),
    liveCalculationSignature({ ...frame.model, recMode: false, progNum: 0,
      fixedDecimals: frame.model.fixedDecimals ?? null, numberedMemoryAction: frame.model.numberedMemoryAction ?? null })]);
}

function phoneCalculation() {
  return { model: selected && !configurationBridge ? personalSnapshot : calc.model,
    keypad: selected && !configurationBridge ? personalKeypad : keypadMode, hArmed, hWithG };
}

function migrateOfflineBaseline(signature) {
  if (!signature) return signature;
  try {
    const parts = JSON.parse(signature);
    // The legacy baseline always normalized recording to off.
    if (Array.isArray(parts) && parts.length === 4) {
      parts.splice(3, 0, [false, 0, []]);
      return JSON.stringify(parts);
    }
  } catch {}
  return signature;
}

function saveOfflineBaseline(signature) {
  offlineBaseline = signature;
  try {
    if (signature === null) localStorage.removeItem(offlineBaselineKey);
    else localStorage.setItem(offlineBaselineKey, signature);
  } catch {}
}

let publishedCalculationConflict = "";

function calculationDifferences(phone, watch) {
  const differences = [];
  const add = (label, left, right) => {
    if (Object.is(left, right)) return;
    differences.push({ label, phone: String(left), watch: String(right) });
  };
  const p = phone.model, w = watch.model;
  const recordingLabel = model => model.recMode ? "On, slot " + ((model.progNum || 0) + 1) : "Off";
  add("Recording", recordingLabel(p), recordingLabel(w));
  add("Display", p.display, w.display);
  const describeKeypad = mode => mode?.startsWith("custom-")
    ? "Custom keypad " + (KEYPAD_MODES.indexOf(mode) + 1) : mode ?? "Unknown";
  add("Keypad", describeKeypad(phone.keypad), describeKeypad(watch.keypad));
  for (const [key, label] of [["x", "X"], ["y", "Y"], ["z", "Z"], ["t", "T"], ["stored", "ST"], ["lastX", "Last X"]]) {
    if (key === "x" && String(p.x) === p.display && String(w.x) === w.display) continue;
    add(label, p[key], w[key]);
  }
  p.numberedRegisters.forEach((value, i) => add("Storage " + i, value, w.numberedRegisters[i]));
  p.tvmRegisters.forEach((value, i) => add("TVM " + TVM_REGISTER_LABELS[i], value, w.tvmRegisters[i]));
  const watchStats = registerEntries("stats", w);
  registerEntries("stats", p).forEach(({ label, value }, i) => add(label, value, watchStats[i].value));
  add("TVM payment timing", p.tvmBegins ? "Beginning" : "End", w.tvmBegins ? "Beginning" : "End");
  add("Decimal format", p.fixedDecimals ?? "Auto", w.fixedDecimals ?? "Auto");
  const shifts = ({ model, hArmed, hWithG }) =>
    [model.gMode && "F", (model.fMode || hWithG) && "G", hArmed && "H"].filter(Boolean).join(" + ") || "None";
  add("Shift keys", shifts(phone), shifts(watch));
  return differences;
}

function setCalculationConflict(conflict) {
  calculationConflict = conflict;
  publishCalculationConflict();
}

function publishCalculationConflict() {
  const differences = calculationConflict && offlineWatchFrame
    ? calculationDifferences(phoneCalculation(), offlineWatchFrame) : [];
  const fields = {
    _calculationConflict: String(calculationConflict),
    _calculationDifferences: JSON.stringify(differences)
  };
  const signature = JSON.stringify(fields);
  if (signature === publishedCalculationConflict) return;
  publishedCalculationConflict = signature;
  configurationBridge?.postMessage(fields);
}

function encodedCalculatorFrame(frame) {
  return JSON.stringify(frame, (_, value) => {
    if (typeof value !== "number" || Number.isFinite(value)) return value;
    return value === Infinity ? "+Infinity" : String(value);
  });
}

function copyPhoneCalculation() {
  if (pendingCalculationCopy || !offlineWatchFrame || !configurationBridge) return false;
  const phone = phoneCalculation();
  pendingCalculationCopy = calculationSignature(phone);
  configurationBridge.postMessage({
    _copyCalculation: encodedCalculatorFrame(phone),
    _expectedCalculation: encodedCalculatorFrame(offlineWatchFrame)
  });
  return true;
}

window.resolveRetroRPNCalculationConflict = function (keepPhone) {
  if (!calculationConflict || !offlineWatchFrame || !liveMirrorEnabled) return;
  if (keepPhone) {
    // The selected calculation is already on the phone. Keep it visible and
    // dismiss the choice while the Watch checks and applies the copy.
    if (!copyPhoneCalculation()) return;
    setCalculationConflict(false);
    publishLiveSyncStatus("pending");
  } else {
    const frame = offlineWatchFrame;
    saveOfflineBaseline(null);
    offlineWatchFrame = pendingCalculationCopy = null;
    setCalculationConflict(false);
    window.applyRetroRPNLiveCalculator(encodedCalculatorFrame(frame), 0, true);
    configurationBridge?.postMessage({ _restartLiveSession: "true" });
  }
};

window.finishRetroRPNCalculationCopy = function (accepted) {
  if (!pendingCalculationCopy) return;
  const sent = pendingCalculationCopy;
  pendingCalculationCopy = null;
  if (!liveMirrorEnabled || !offlineBaseline) return;
  if (!accepted) {
    setCalculationConflict(true);
    configurationBridge?.postMessage({ _refreshLiveCalculation: "true" });
    return;
  }
  saveOfflineBaseline(sent);
  setCalculationConflict(false);
  publishLiveSyncStatus("pending");
  // A new frame confirms the copy. Keep any iPhone edits made during the request.
  if (offlineWatchFrame && calculationSignature(offlineWatchFrame) === sent) {
    window.applyRetroRPNLiveCalculator(encodedCalculatorFrame(offlineWatchFrame), 0);
  } else {
    offlineWatchFrame = null;
  }
  configurationBridge?.postMessage({ _refreshLiveCalculation: "true" });
};

function confirmLiveReadout(frame) {
  liveSyncDetail = "";
  if (pendingMirrorInputs.length) return "pending";
  if (frame.watchPresentation === "stopwatch" || frame.watchPresentation === "view" ||
      showsSettings || showsPortrait || showsOutpost || (mirrorDisplayExpanded && expandedPane !== "main")) {
    return "otherView";
  }
  const phone = visibleCalculator().readout(0)
    .map(cell => cell.glyph + (cell.dot ? "." : "")).join("").trim().toUpperCase();
  const readoutDiffers = frame.watchReadout != null && phone !== frame.watchReadout.trim().toUpperCase();
  if (frame.watchPresentation === "practice" || readoutDiffers) {
    if (frame.watchPresentation !== "practice" && readoutDiffers) {
      const shown = {
        model: visibleCalculator().model, keypad: keypadMode,
        hArmed: isUsingLiveCalculator() ? mirrorShift.armed : hArmed,
        hWithG: isUsingLiveCalculator() ? mirrorShift.withG : hWithG
      };
      if (calculationSignature(shown) === calculationSignature(frame)) {
        liveSyncDetail = "Displays differ because of a local rate or formatting";
      }
    }
    return "different";
  }
  return "confirmed";
}

window.applyRetroRPNLiveCalculator = function (json, acknowledgedInput = -1, immediate = false) {
  if (!liveMirrorEnabled) return;
  const frame = JSON.parse(json, (key, value) => key !== "display" &&
    (value === "+Infinity" || value === "-Infinity" || value === "NaN") ? Number(value) : value);
  pendingMirrorFrame = { frame, acknowledgedInput };
  // Conflict reconciliation also runs while the Calculator tab is hidden
  // and WebKit can suspend animation callbacks.
  if (immediate || offlineBaseline || frame.wakeSyncToken) {
    cancelAnimationFrame(mirrorRender);
    applyPendingMirrorFrame();
  } else if (!mirrorRender) {
    mirrorRender = requestAnimationFrame(applyPendingMirrorFrame);
  }
};

function applyPendingMirrorFrame() {
  mirrorRender = 0;
  if (!liveMirrorEnabled || !pendingMirrorFrame) return;
  const previous = liveMirrorFrame;
  const { frame, acknowledgedInput } = pendingMirrorFrame;
  pendingMirrorFrame = null;
  lastLiveFrameAt = Date.now();
  if (offlineBaseline) {
    publishLiveSyncStatus("pending");
    offlineWatchFrame = frame;
    if (pendingCalculationCopy) return;
    const phone = calculationSignature(phoneCalculation());
    const watch = calculationSignature(frame);
    if (phone !== watch && phone !== offlineBaseline) {
      if (watch === offlineBaseline && !calculationConflict) copyPhoneCalculation();
      else setCalculationConflict(true);
      return;
    }
    saveOfflineBaseline(null);
    offlineWatchFrame = null;
    setCalculationConflict(false);
    mirrorDisplayExpanded = calc.model.fullscreen;
  }
  const watchChanged = selected && previous && previous.watchRevision !== frame.watchRevision &&
    (previous.keypad !== frame.keypad || previous.hArmed !== frame.hArmed || previous.hWithG !== frame.hWithG ||
     liveCalculationSignature(previous.model) !== liveCalculationSignature(frame.model));
  const confirmedSwipe = pendingMirrorInputs.find(input => input.code === -3 && input.sequence <= acknowledgedInput);
  const rejected = pendingMirrorInputs.some(input => input.sequence === frame.rejectedInput);
  const acknowledged = pendingMirrorInputs.filter(input => input.sequence <= acknowledgedInput);
  const expected = acknowledged.at(-1);
  const storageMismatch = expected?.expectedStored !== undefined &&
    previous?.watchRevision === frame.watchRevision && acknowledged.some(input => input.changedStorage) &&
    !Object.is(expected.expectedStored, frame.model.stored);
  if (rejected || storageMismatch || (confirmedSwipe && confirmedSwipe.keypad !== frame.keypad)) {
    // Preserve the local calculation when the acknowledged result disagrees.
    const snapshot = { ...mirrorCalculator.model, fullscreen: mirrorDisplayExpanded };
    calc.restore(snapshot);
    hArmed = mirrorShift.armed;
    hWithG = mirrorShift.withG;
    saveOfflineBaseline(calculationSignature(previous));
    offlineWatchFrame = frame;
    pendingMirrorInputs = [];
    setCalculationConflict(true);
    publishLiveSyncStatus("pending");
    render();
    return;
  }
  liveMirrorFrame = frame;
  mirrorPredictionReady = acknowledgedInput >= 0;
  pendingMirrorInputs = pendingMirrorInputs.filter(input => input.sequence > acknowledgedInput);
  const desiredKeypad = pendingMirrorInputs.findLast(input => input.code === -3)?.keypad ?? frame.keypad;
  const changedKeypad = isUsingLiveCalculator() && KEYPAD_MODES.includes(desiredKeypad) && keypadMode !== desiredKeypad;
  if (changedKeypad) keypadMode = desiredKeypad;
  if (confirmedSwipe && pendingMirrorInputs.length) transmitMirrorInputs();
  replayMirrorInputs();
  if (watchChanged) endPractice();
  if (isUsingLiveCalculator() && liveMirrorFrame.model.recMode &&
      (!previous?.model.recMode || previous.model.progNum !== liveMirrorFrame.model.progNum)) {
    statePane = "macros";
  }
  scheduleLiveCheckpoint();
  if (changedKeypad) render();
  else {
    paintLiveCalculation();
  }
  if (frame.wakeSyncToken && pendingMirrorInputs.length === 0) {
    configurationBridge?.postMessage({ _watchWakeReady: frame.wakeSyncToken });
  }
  publishLiveSyncStatus(confirmLiveReadout(frame));
}

function scheduleCompanionConfiguration() {
  if (!configurationBridge || configurationScheduled) return;
  configurationScheduled = true;
  setTimeout(() => {
    configurationScheduled = false;
    if (Object.keys(incomingConfiguration).length) {
      if (selected !== null || calc.model.recMode || calc.repeatJob || calc.playFrames.length ||
          calc.holdCheckpoint || document.querySelector(".conversion-editor[open]")) {
        scheduleCompanionConfiguration();
        return;
      }
      const fields = Object.fromEntries(Object.entries(incomingConfiguration).map(([key, value]) => [key, JSON.parse(value)]));
      incomingConfiguration = {};
      if (fields.layout?.pages?.length) {
        cancelCurrencyOperation();
        pageConfigs = fields.layout.pages;
        keyAssignments = {
          ...Object.fromEntries(Object.entries(keyAssignments).filter(([key, entry]) =>
            !hasAssignedConversion(entry) && pageConfigs.some(page => key.startsWith(page.mode + ".")))),
          ...fields.layout.assignments
        };
        const previous = configuredConversions;
        configuredConversions = fields.layout.conversions;
        for (const [id, cached] of Object.entries(previous)) {
          const incoming = configuredConversions[id] ?? defaultConversionChoice(Number(id));
          if (cached.category === "Currency" && !cached.manual && incoming?.category === "Currency" &&
              !incoming.manual && incoming.from?.short === cached.from?.short && incoming.to?.short === cached.to?.short) {
            configuredConversions[id] = { ...incoming, rate: cached.rate, date: cached.date, fetched: cached.fetched, lastUsed: cached.lastUsed };
          }
        }
      }
      const keyEdits = Object.entries(fields).filter(([key]) => key.startsWith("key."));
      for (const [field, entry] of keyEdits) {
        const key = field.slice(4);
        if (keyAssignments[key] && hasAssignedConversion(keyAssignments[key])) continue;
        if (!pageConfigs.some(page => key.startsWith(page.mode + "."))) continue;
        if (entry == null) delete keyAssignments[key];
        else keyAssignments[key] = entry;
      }
      if (fields.layout || keyEdits.length) {
        saveKeyAssignments();
        installKeypadPages(pageConfigs.some(page => page.mode === keypadMode) ? keypadMode : pageConfigs[0].mode);
      }
      if (fields.usesLed !== undefined) usesLed = fields.usesLed;
      if (fields.leftHanded !== undefined) leftHanded = fields.leftHanded;
      if (fields.shiftLabels !== undefined) shiftLabels = fields.shiftLabels;
      if (fields.stackXOnTop !== undefined) stackXOnTop = fields.stackXOnTop;
      for (const key of ["usesLed", "leftHanded", "shiftLabels", "stackXOnTop"]) {
        if (key in fields) savePreference(key, fields[key]);
      }
      if (CONTRAST_LEVELS.includes(fields.contrast)) {
        displayContrast = fields.contrast;
        localStorage.setItem("retrorpn.contrast", displayContrast);
      }
      if (fields.angleUnit in ANGLE_UNITS) {
        calc.angleUnit = fields.angleUnit;
        localStorage.setItem("retrorpn.angleUnit", calc.angleUnit);
      }
      if (Object.keys(fields).some(key => key.startsWith("macro."))) {
        const programs = personalSnapshot.programs.map((program, index) => fields[`macro.${index}`] ?? program);
        calc.applySyncedPrograms(programs);
      }
      applyRollArrows();
      render();
    }
    sendCompanionConfiguration();
  }, 350);
}

function render() {
  rememberCalculatorState();
  if (calculationConflict) publishCalculationConflict();
  if (resumeCalculator) {
    resumeCalculator.hidden = selected === null;
    resumeCalculator.parentElement.hidden = selected === null;
  }
  if (resumeCompact) resumeCompact.hidden = selected === null;
  if (!isUsingLiveCalculator() && calc.model.fullscreen) {
    hArmed = false;
    hWithG = false;
  }
  const syncPageClass = (element, mode) => {
    element.classList.toggle("left-handed", leftHanded);
    element.classList.toggle("has-letter-macros", hasLetterMacros(mode));
    element.classList.toggle("recording-macro", visibleCalculator().model.recMode);
  };
  for (const copy of wrapCopies) syncPageClass(copy, copy.dataset.mode);
  for (const page of keypadPages) {
    const active = page.mode === keypadMode;
    syncPageClass(page.element, page.mode);
    page.element.inert = !active;
    if (active) buttons = page.buttons;
  }
  for (const page of keypadPages) page.buttons[H_KEY]?.setAttribute("aria-pressed", String(page.mode === keypadMode && hArmed));
  keypadIndicators.classList.toggle("led", usesLed);
  keypadIndicators.setAttribute("aria-label", pageTitle(keypadMode) + " keypad");
  if (!keypadPointer?.moved) moveKeypadTrack();
  keypadTrack.dataset.contrast = displayContrast.toLowerCase();
  syncKeys();
  renderShiftFaces();
  layoutWatch();
  const visibleKeypad = keypadPages.find(page => page.mode === keypadMode)?.element;
  if (visibleKeypad) fitKeyFaces(visibleKeypad);
  renderLcd();
  renderState();
  censorAudience();
}

const KEYBOARD = {
  0: 16, 1: 11, 2: 12, 3: 13, 4: 6, 5: 7, 6: 8, 7: 1, 8: 2, 9: 3,
  ".": 17, ",": 17, "+": 15, "-": 10, "*": 5, "/": 0, x: 5, Enter: 14, f: 9, g: 4, h: H_KEY, e: EXPONENT_KEY, E: EXPONENT_KEY,
};

document.addEventListener("keydown", (event) => {
  if (showsOutpost || document.querySelector(".conversion-editor[open]")) return;
  if (isUsingLiveCalculator()) {
    if (mirrorDisplayExpanded && event.key === "Escape") {
      if (document.querySelector(".conversion-editor[open]")) return;
      event.preventDefault();
      if (showsSettings) showSettings(false);
      else closeExpandedDisplay();
    } else if (event.target === lcd && (event.key === "Enter" || event.key === " ") && liveMirrorFrame) {
      event.preventDefault();
      mirrorDisplayExpanded = !mirrorDisplayExpanded;
      render();
    } else if (mirrorDisplayExpanded) {
      return;
    } else if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "z") {
      event.preventDefault();
      sendMirrorKey(event.shiftKey ? -2 : -1);
    } else if (!event.metaKey && !event.ctrlKey && !event.altKey && Object.hasOwn(KEYBOARD, event.key)) {
      event.preventDefault();
      userPress(KEYBOARD[event.key]);
    }
    return;
  }
  if (showsSettings) {
    if (event.key === "Escape") showSettings(false);
    return;
  }
  if (event.metaKey || event.ctrlKey || event.altKey) {
    if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "z") {
      event.preventDefault();
      if (event.shiftKey) redoOne();
      else undoOne();
    }
    return;
  }
  if (event.key === "\\") {
    event.preventDefault();
    showingSomeone = !showingSomeone;
    render();
    return;
  }
  if (event.key === "Escape" && calc.model.fullscreen && !showsPortrait) {
    closeExpandedDisplay();
    return;
  }
  const target = event.target;
  if (target && (target.tagName === "INPUT" || target.tagName === "TEXTAREA")) return;
  if (event.key === "Enter" && target?.closest?.("button")) return;
  const code = KEYBOARD[event.key];
  if (code === undefined || (code === H_KEY && (!isAdvanced() || calc.model.fullscreen || event.repeat))) return;
  event.preventDefault();
  userPress(code);
  flash(code);
});

const crown = document.getElementById("crown");
let crownDrag = null;
let crownAccum = 0;
crown.addEventListener("pointerdown", (event) => {
  if (crownDrag || !event.isPrimary || event.button !== 0) return;
  event.preventDefault();
  crownDrag = { id: event.pointerId, y: event.clientY };
  crownAccum = 0;
  crown.setPointerCapture(event.pointerId);
});
crown.addEventListener("pointermove", (event) => {
  if (!crownDrag || event.pointerId !== crownDrag.id) return;
  crownAccum += event.clientY - crownDrag.y;
  crownDrag.y = event.clientY;
  while (crownAccum >= 16) {
    crownAccum -= 16;
    const storage = lcd.querySelector(".lcd-storage-rows");
    // Dragging down undoes. That same direction moves back toward register 0.
    if (storage) scrollStorage(storage, -1);
    else undoOne();
  }
  while (crownAccum <= -16) {
    crownAccum += 16;
    const storage = lcd.querySelector(".lcd-storage-rows");
    if (storage) scrollStorage(storage, 1);
    else redoOne();
  }
});
const crownEnd = event => {
  if (event.pointerId === crownDrag?.id) crownDrag = null;
};
crown.addEventListener("pointerup", crownEnd);
crown.addEventListener("pointercancel", crownEnd);
crown.addEventListener("lostpointercapture", crownEnd);

function scrollStorage(readout, direction) {
  const [first, second] = readout.children;
  const pitch = second.getBoundingClientRect().top - first.getBoundingClientRect().top;
  const behavior = matchMedia("(prefers-reduced-motion: reduce)").matches ? "instant" : "smooth";
  readout.scrollTo({ top: (Math.round(readout.scrollTop / pitch) + direction) * pitch, behavior });
}

function storageScroller(readout, onClick) {
  const panel = document.createElement("div");
  panel.className = "lcd-storage-panel";
  const rail = document.createElement("div");
  rail.className = "lcd-storage-controls";
  const buttons = [-1, 1].map(direction => {
    const button = document.createElement("button");
    button.type = "button";
    button.setAttribute("aria-label", direction < 0 ? "Scroll up" : "Scroll down");
    button.className = direction < 0 ? "storage-up" : "storage-down";
    button.addEventListener("click", () => scrollStorage(readout, direction));
    rail.append(button);
    return button;
  });
  const update = () => {
    buttons[0].disabled = readout.scrollTop <= 1;
    buttons[1].disabled = readout.scrollTop + readout.clientHeight >= readout.scrollHeight - 1;
  };
  let gesture = null;
  let dragged = false;
  readout.addEventListener("pointerdown", (event) => {
    if (!event.isPrimary || event.button !== 0) return;
    dragged = false;
    gesture = { id: event.pointerId, x: event.clientX, y: event.clientY, top: readout.scrollTop };
  });
  readout.addEventListener("pointermove", (event) => {
    if (event.pointerId !== gesture?.id) return;
    const dy = event.clientY - gesture.y;
    if (!dragged) {
      if (Math.hypot(event.clientX - gesture.x, dy) < 6) return;
      dragged = true;
      if (event.pointerType === "mouse") {
        readout.setPointerCapture(event.pointerId);
        readout.classList.add("storage-dragging");
      }
    }
    if (event.pointerType === "mouse") readout.scrollTop = gesture.top - dy;
  });
  const endGesture = (event) => {
    if (event.pointerId !== gesture?.id) return;
    gesture = null;
    if (event.type === "pointercancel") dragged = true;
    if (readout.classList.contains("storage-dragging")) {
      scrollStorage(readout, 0);
      readout.classList.remove("storage-dragging");
    }
  };
  readout.addEventListener("pointerup", endGesture);
  readout.addEventListener("pointercancel", endGesture);
  readout.addEventListener("lostpointercapture", endGesture);
  readout.addEventListener("click", () => {
    if (!dragged) onClick?.();
  });
  readout.addEventListener("scroll", update, { passive: true });
  panel.append(readout, rail);
  requestAnimationFrame(update);
  return panel;
}

let wheelAccum = 0;
watch.addEventListener("wheel", (event) => {
  const storage = lcd.querySelector(".lcd-storage-rows");
  if (storage?.contains(event.target)) return;
  event.preventDefault();
  if (storage) {
    if (event.deltaY) scrollStorage(storage, Math.sign(event.deltaY));
    return;
  }
  wheelAccum += event.deltaY;
  while (wheelAccum >= 40) {
    wheelAccum -= 40;
    undoOne();
  }
  while (wheelAccum <= -40) {
    wheelAccum += 40;
    redoOne();
  }
}, { passive: false });

new ResizeObserver(() => {
  layoutWatch();
  fitKeyFaces(keypadTrack);
  const canvas = lcd.querySelector(".portrait");
  if (canvas) drawPortrait(canvas);
}).observe(watch);
new ResizeObserver(() => {
  const readout = document.querySelector(".stack-readout");
  if (readout) fitReadout(readout);
}).observe(document.getElementById("state"));
applyRollArrows();
render();
document.documentElement.dataset.calculatorReady = "true";
scheduleCompanionConfiguration();
renderProblems();
syncProblems();
requestAnimationFrame(() => preloadFaces());

document.addEventListener("visibilitychange", refreshRecentlyUsedCurrencies);
setInterval(refreshRecentlyUsedCurrencies, 60_000);
refreshRecentlyUsedCurrencies();
