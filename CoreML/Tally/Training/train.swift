// Trains the two models Tally ships with, using the Create ML framework (macOS only).
//
//   cd CoreML/Tally/Training
//   swift train.swift
//
// Writes ExpenseTagger.mlmodel and SpendForecaster.mlmodel into ../Tally/Models/, plus the two
// generated datasets (expenses.json, forecast.csv) next to this script so they can be inspected.
// The data is synthetic: built from hand-written phrase lists with a fixed random seed, so every run
// produces the same files.

import CreateML
import Foundation
import TabularData

// MARK: - Deterministic random numbers

struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        // SplitMix64
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

var rng = SeededGenerator(state: 51215)

let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let modelsDir = here.deletingLastPathComponent().appendingPathComponent("Tally/Models")
try FileManager.default.createDirectory(at: modelsDir, withIntermediateDirectories: true)

// MARK: - Expense notes (text classifier)

// Each category gets the kind of thing people actually type into a budgeting app: a merchant,
// an item, or both, in no particular grammar.
let phrases: [String: (merchants: [String], items: [String])] = [
    "Groceries": (
        ["BigBasket", "Zepto", "Blinkit", "DMart", "Reliance Fresh", "More supermarket",
         "local kirana", "Nilgiris", "Spencer's", "Swiggy Instamart", "Amazon Fresh", "Flipkart Minutes"],
        ["vegetables", "milk and curd", "rice 5kg", "atta", "eggs", "fruits", "onions tomatoes",
         "toor dal", "cooking oil", "bread", "weekly groceries", "coffee powder", "sugar", "butter", "groceries", "masala packets", "detergent", "bananas", "chicken 1kg", "fish", "biscuits", "household supplies"]),
    "Dining": (
        ["Swiggy", "Zomato", "Saravana Bhavan", "A2B", "Starbucks", "Domino's", "KFC",
         "Third Wave Coffee", "office canteen", "Burma Burma", "biryani place"],
        ["lunch", "dinner", "breakfast", "coffee", "pizza", "biryani", "dosa", "snacks",
         "team lunch", "chai and samosa", "late night order", "brunch", "meals", "takeaway", "food delivery", "ice cream", "juice", "restaurant bill", "parotta", "sandwich", "cafe"]),
    "Transport": (
        ["Uber", "Ola", "Rapido", "Namma Metro", "Chennai Metro", "IRCTC", "Indian Oil",
         "HP petrol bunk", "FASTag", "Redbus", "Uber Moto"],
        ["cab to office", "auto fare", "petrol", "metro card recharge", "train ticket",
         "bus ticket", "toll", "parking", "bike service", "airport drop", "ride home", "taxi", "fuel", "car wash", "tyre puncture", "rental scooter", "commute", "bike taxi"]),
    "Bills": (
        ["Airtel", "Jio", "BESCOM", "TNEB", "ACT Fibernet", "Tata Play", "LIC",
         "society maintenance", "landlord", "gas agency"],
        ["electricity bill", "postpaid bill", "broadband", "rent", "DTH recharge",
         "water bill", "insurance premium", "maintenance charges", "gas cylinder",
         "mobile recharge", "wifi bill", "phone bill", "EMI", "credit card bill", "society dues", "piped gas", "house tax", "postpaid"]),
    "Shopping": (
        ["Amazon", "Flipkart", "Myntra", "Decathlon", "Croma", "IKEA", "Nykaa", "Ajio",
         "Lifestyle", "Apple Store", "Amazon Basics"],
        ["shoes", "t-shirt", "headphones", "phone case", "kurta", "backpack", "bedsheet",
         "charger cable", "running shorts", "jeans", "desk lamp", "gift for amma", "watch", "sunglasses", "saree", "speaker", "mixer grinder", "sofa cover", "keyboard", "clothes", "furniture"]),
    "Health": (
        ["Apollo Pharmacy", "MedPlus", "PharmEasy", "1mg", "Cult.fit", "dentist",
         "Practo", "eye clinic", "diagnostics lab", "physio"],
        ["medicines", "blood test", "gym membership", "doctor consultation", "vitamins",
         "cough syrup", "dental cleaning", "spectacles", "health checkup", "yoga class", "pharmacy", "clinic visit", "scan", "pills", "lab report", "physiotherapy", "vaccination", "contact lenses"]),
    "Entertainment": (
        ["BookMyShow", "PVR", "Netflix", "Spotify", "Amazon Prime Video", "Apple Music", "Hotstar", "PlayStation Store",
         "Steam", "Wonderla", "Kindle"],
        ["movie tickets", "subscription", "concert", "game", "ebook", "standup show",
         "bowling", "theme park", "album", "cricket match tickets", "streaming plan", "music", "comedy show", "arcade", "audiobook", "play", "gaming", "annual plan"]),
]

let templates: [(String, String) -> String] = [
    { m, i in "\(m) \(i)" },
    { m, i in "\(i) \(m)" },
    { m, _ in m },
    { _, i in i },
    { m, i in "\(i) at \(m)" },
    { m, i in "\(m) - \(i)" },
    { m, i in "paid \(m) for \(i)" },
    { m, i in "\(i.capitalized) (\(m))" },
]

var expenseRows: [(text: String, label: String)] = []
for (label, lists) in phrases.sorted(by: { $0.key < $1.key }) {
    var seen = Set<String>()
    while seen.count < 120 {
        let m = lists.merchants.randomElement(using: &rng)!
        let i = lists.items.randomElement(using: &rng)!
        var note = templates.randomElement(using: &rng)!(m, i)
        if Bool.random(using: &rng) { note = note.lowercased() }
        if seen.insert(note).inserted { expenseRows.append((note, label)) }
    }
}
expenseRows.shuffle(using: &rng)

let expenseJSON = expenseRows.map { ["text": $0.text, "label": $0.label] }
try JSONSerialization.data(withJSONObject: expenseJSON, options: [.prettyPrinted, .sortedKeys])
    .write(to: here.appendingPathComponent("expenses.json"))

let textFrame = DataFrame(columns: [
    Column(name: "text", contents: expenseRows.map(\.text)).eraseToAnyColumn(),
    Column(name: "label", contents: expenseRows.map(\.label)).eraseToAnyColumn(),
])
let (textTrain, textTest) = textFrame.randomSplit(by: 0.8, seed: 7)

var clock = ContinuousClock.now
let tagger = try MLTextClassifier(
    trainingData: DataFrame(textTrain), textColumn: "text", labelColumn: "label",
    parameters: .init(algorithm: .maxEnt(revision: 1)))
let taggerTrainTime = ContinuousClock.now - clock
let taggerEval = tagger.evaluation(on: DataFrame(textTest), textColumn: "text", labelColumn: "label")

try tagger.write(
    to: modelsDir.appendingPathComponent("ExpenseTagger.mlmodel"),
    metadata: MLModelMetadata(
        author: "Hari51215",
        shortDescription: "Tags a free-text expense note with one of seven spending categories.",
        license: "MIT",
        version: "1.0",
        additional: ["dataset": "synthetic, \(expenseRows.count) notes"]))

print("ExpenseTagger: \(expenseRows.count) rows, trained in \(taggerTrainTime)")
print("  training accuracy:   \(String(format: "%.1f%%", (1 - tagger.trainingMetrics.classificationError) * 100))")
print("  validation accuracy: \(String(format: "%.1f%%", (1 - tagger.validationMetrics.classificationError) * 100))")
print("  test accuracy:       \(String(format: "%.1f%%", (1 - taggerEval.classificationError) * 100))")

// The random split above shares merchants and items with the training set, so it flatters the
// model. These notes are written by hand with merchants and wording the generator never uses.
let heldOut: [(String, String)] = [
    ("Nature's Basket cheese", "Groceries"), ("Ratnadeep monthly stock", "Groceries"),
    ("paneer and capsicum", "Groceries"), ("Country Delight milk", "Groceries"),
    ("Meghana Foods biryani", "Dining"), ("Truffles burger", "Dining"),
    ("filter coffee at Murugan Idli", "Dining"), ("Chai Point", "Dining"),
    ("Blu Smart cab", "Transport"), ("Yulu bike", "Transport"),
    ("diesel for car", "Transport"), ("flight to Delhi IndiGo", "Transport"),
    ("Hathway internet", "Bills"), ("Vi recharge", "Bills"),
    ("house rent October", "Bills"), ("property tax", "Bills"),
    ("Uniqlo jacket", "Shopping"), ("boAt earbuds", "Shopping"),
    ("Pepperfry chair", "Shopping"), ("Tanishq earrings", "Shopping"),
    ("Netmeds tablets", "Health"), ("Manipal hospital OPD", "Health"),
    ("protein powder", "Health"), ("knee x-ray", "Health"),
    ("Sony LIV yearly", "Entertainment"), ("Audible", "Entertainment"),
    ("IPL tickets", "Entertainment"), ("escape room", "Entertainment"),
]
var heldOutCorrect = 0
for (note, label) in heldOut {
    let guess = try tagger.prediction(from: note)
    if guess == label { heldOutCorrect += 1 } else { print("  miss: \"\(note)\" → \(guess) (want \(label))") }
}
print("  hand-written held-out accuracy: \(heldOutCorrect)/\(heldOut.count)")

// MARK: - Monthly spend history (boosted tree regressor)

// One row = one category in one month. The three previous months' totals plus how many
// transactions happened last month predict next month's total. The hidden rule is a weighted
// average with a trend term, a category-specific "lumpiness", and noise, so the trees have
// something non-trivial to learn.
let baseSpend: [String: Double] = [
    "Groceries": 9_000, "Dining": 6_500, "Transport": 4_000, "Bills": 12_000,
    "Shopping": 7_000, "Health": 2_500, "Entertainment": 1_800,
]
let lumpiness: [String: Double] = [
    "Groceries": 0.08, "Dining": 0.2, "Transport": 0.12, "Bills": 0.04,
    "Shopping": 0.45, "Health": 0.5, "Entertainment": 0.3,
]

func gaussian(_ sigma: Double) -> Double {
    let u1 = Double.random(in: Double.ulpOfOne..<1, using: &rng)
    let u2 = Double.random(in: 0..<1, using: &rng)
    return sigma * (-2 * Foundation.log(u1)).squareRoot() * cos(2 * .pi * u2)
}

var categoryCol: [String] = [], m3: [Double] = [], m2: [Double] = [], m1: [Double] = []
var txns: [Int] = [], nextCol: [Double] = []

for _ in 0..<1_200 {
    let category = baseSpend.keys.sorted().randomElement(using: &rng)!
    let scale = baseSpend[category]! * Double.random(in: 0.5...1.8, using: &rng)
    let trend = Double.random(in: -0.08...0.12, using: &rng)
    let lumpy = lumpiness[category]!
    func month(_ k: Double) -> Double {
        max(0, scale * (1 + trend * k) * (1 + gaussian(lumpy)))
    }
    let a = month(0), b = month(1), c = month(2)
    let count = max(1, Int((c / (baseSpend[category]! / 18)).rounded()) + Int(gaussian(2)))
    let weighted = 0.2 * a + 0.3 * b + 0.5 * c
    let next = max(0, weighted * (1 + trend) + (c - a) * 0.15 + gaussian(lumpy * scale * 0.5))
    categoryCol.append(category)
    m3.append(a.rounded()); m2.append(b.rounded()); m1.append(c.rounded())
    txns.append(count); nextCol.append(next.rounded())
}

var forecastFrame = DataFrame()
forecastFrame.append(column: Column(name: "category", contents: categoryCol))
forecastFrame.append(column: Column(name: "threeMonthsAgo", contents: m3))
forecastFrame.append(column: Column(name: "twoMonthsAgo", contents: m2))
forecastFrame.append(column: Column(name: "lastMonth", contents: m1))
forecastFrame.append(column: Column(name: "transactions", contents: txns))
forecastFrame.append(column: Column(name: "nextMonth", contents: nextCol))
try forecastFrame.writeCSV(to: here.appendingPathComponent("forecast.csv"))

let (fTrain, fTest) = forecastFrame.randomSplit(by: 0.8, seed: 7)

clock = ContinuousClock.now
var treeParams = MLBoostedTreeRegressor.ModelParameters()
treeParams.maxDepth = 4
treeParams.maxIterations = 200
treeParams.minChildWeight = 20
treeParams.stepSize = 0.05
treeParams.rowSubsample = 0.8
treeParams.randomSeed = 7
let forecaster = try MLBoostedTreeRegressor(
    trainingData: DataFrame(fTrain), targetColumn: "nextMonth", parameters: treeParams)
let forecastTrainTime = ContinuousClock.now - clock
let forecastEval = forecaster.evaluation(on: DataFrame(fTest))

try forecaster.write(
    to: modelsDir.appendingPathComponent("SpendForecaster.mlmodel"),
    metadata: MLModelMetadata(
        author: "Hari51215",
        shortDescription: "Estimates next month's spend in a category from the last three months.",
        license: "MIT",
        version: "1.0",
        additional: ["currency": "INR", "dataset": "synthetic, 1200 rows"]))

print("SpendForecaster: 1200 rows, trained in \(forecastTrainTime)")
print("  training RMSE:   \(String(format: "%.0f", forecaster.trainingMetrics.rootMeanSquaredError))")
print("  validation RMSE: \(String(format: "%.0f", forecaster.validationMetrics.rootMeanSquaredError))")
print("  test RMSE:       \(String(format: "%.0f", forecastEval.rootMeanSquaredError))")
print("  test max error:  \(String(format: "%.0f", forecastEval.maximumError))")

// Baseline the trees have to beat: "next month = last month".
let naive = zip(DataFrame(fTest)["lastMonth", Double.self], DataFrame(fTest)["nextMonth", Double.self])
    .map { pow(($0 ?? 0) - ($1 ?? 0), 2) }
print("  naive last-month RMSE: \(String(format: "%.0f", (naive.reduce(0, +) / Double(naive.count)).squareRoot()))")
