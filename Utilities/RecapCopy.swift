import Foundation

/// Centralized, deterministic caption copy for PaTrack Recap.
/// All captions are friendly, short (under 12 words), light Taglish-welcome, and never shaming.
enum RecapCopy {
    // MARK: - Intro Slide

    static func introCaption(for data: RecapMonthData) -> String {
        pick(
            from: [
                "Let's rewind how your pesos moved this month.",
                "Ready ka na? Here's your \(data.monthName) money story.",
                "Every tap, merienda, and transfer — summed up.",
                "Time to see where \(data.monthName) took your wallet.",
                "Your pocket kept receipts. Let's take a look!"
            ],
            seed: data.deterministicSeed,
            salt: 1
        )
    }

    // MARK: - Total Spent Slide

    static func totalSpentCaption(for data: RecapMonthData) -> String {
        if let change = data.spentChangePercent {
            if change <= -5 {
                return pick(
                    from: [
                        "Down \(abs(change))% from last month. Tipid mode unlocked!",
                        "Nice! You spent \(abs(change))% less than last month.",
                        "Wallet breathing easier — \(abs(change))% lighter this month.",
                        "Solid discipline! \(abs(change))% lower than last month.",
                        "Slow clap for spending \(abs(change))% less. Galing!"
                    ],
                    seed: data.deterministicSeed,
                    salt: 2
                )
            } else if change >= 5 {
                return pick(
                    from: [
                        "Up \(change)% vs last month. Busy month, huh?",
                        "A livelier month — \(change)% more spent than before.",
                        "Up \(change)% from last month. Hope it brought smiles!",
                        "Your pesos worked \(change)% harder this \(data.monthName).",
                        "Up \(change)% vs last month — new memories cost a little!"
                    ],
                    seed: data.deterministicSeed,
                    salt: 3
                )
            } else {
                return pick(
                    from: [
                        "Steady pace — right around last month's total.",
                        "Consistent! Almost identical to last month's spending.",
                        "Balanced rhythm — your wallet kept things chill.",
                        "Same energy as last month. Predictable is peaceful!",
                        "Right on track with your usual monthly groove."
                    ],
                    seed: data.deterministicSeed,
                    salt: 4
                )
            }
        }

        return pick(
            from: [
                "Fresh baseline set! Here's your \(data.monthName) total.",
                "Every peso tracked with zero guesswork. Nice start!",
                "Your \(data.monthName) total is officially on the board.",
                "First full look at your \(data.monthName) spending rhythm.",
                "Clean tracking! Now you know your exact number."
            ],
            seed: data.deterministicSeed,
            salt: 5
        )
    }

    // MARK: - Top Category & Personality Slide (5+ variants per personality)

    static func personalityCaption(for data: RecapMonthData) -> String {
        let category = data.topCategory ?? .others
        switch category {
        case .food:
            return pick(
                from: [
                    "Good food, good mood. Sulit ang cravings!",
                    "Your wallet's love language is definitely merienda.",
                    "Well-fed and happy — Food led the way!",
                    "Kain muna bago lahat. Respect the appetite!",
                    "Every great story starts with something masarap."
                ],
                seed: data.deterministicSeed,
                salt: 11
            )
        case .transport:
            return pick(
                from: [
                    "Always on the move — places to be!",
                    "Biyahe life chose you this \(data.monthName).",
                    "From point A to B, you stayed moving.",
                    "Your wallet racked up serious mileage this month!",
                    "Commute champion — getting there always counts."
                ],
                seed: data.deterministicSeed,
                salt: 12
            )
        case .shopping:
            return pick(
                from: [
                    "Add to cart? More like add to heart!",
                    "You treated yourself well this \(data.monthName).",
                    "Checkout game strong — hope you love your finds!",
                    "Budol or blessing? Either way, enjoy it!",
                    "Fresh picks landed right at your doorstep."
                ],
                seed: data.deterministicSeed,
                salt: 13
            )
        case .entertainment:
            return pick(
                from: [
                    "Good vibes only — you earned the downtime!",
                    "Rest and fun are part of the budget too.",
                    "You made time to unwind. Love that for you!",
                    "Work hard, chill harder — balance achieved.",
                    "Great memories beat boring weekends every time."
                ],
                seed: data.deterministicSeed,
                salt: 14
            )
        case .loadAndData:
            return pick(
                from: [
                    "Zero dead spots — connected all month long!",
                    "Strong signal, stronger online presence this month.",
                    "Never offline, always in the loop!",
                    "Load topped up, group chats never left hanging.",
                    "Staying connected was your number-one priority."
                ],
                seed: data.deterministicSeed,
                salt: 15
            )
        case .school:
            return pick(
                from: [
                    "Investing in your brain always pays off!",
                    "Notes, prints, and hustle — future you says thanks.",
                    "Academic era going strong this \(data.monthName)!",
                    "Laban lang! Every school peso is an upgrade.",
                    "Smart spending for an even smarter you."
                ],
                seed: data.deterministicSeed,
                salt: 16
            )
        case .health:
            return pick(
                from: [
                    "Health is wealth — proud of you for showing up!",
                    "Taking care of yourself is always worth it.",
                    "Self-care came first this \(data.monthName). Nice!",
                    "Body and mind thanked you this month.",
                    "Best investment? Always your own well-being."
                ],
                seed: data.deterministicSeed,
                salt: 17
            )
        case .bills:
            return pick(
                from: [
                    "Adulting level 100 — bills handled on time!",
                    "Lights on, bills paid, peace of mind secured.",
                    "Super responsible energy all \(data.monthName) long!",
                    "Priorities straight — essentials came first.",
                    "Quietly winning at real-life responsibilities."
                ],
                seed: data.deterministicSeed,
                salt: 18
            )
        case .savings:
            return pick(
                from: [
                    "Future you is already smiling right now!",
                    "Ipon goals looking super strong this month!",
                    "You paid yourself first — elite money habit.",
                    "Stacking pesos quietly like a pro!",
                    "Steady savings energy. Keep that momentum!"
                ],
                seed: data.deterministicSeed,
                salt: 19
            )
        case .others:
            return pick(
                from: [
                    "Unpredictable and iconic — keeping your budget interesting!",
                    "A little bit of everything this \(data.monthName).",
                    "Your wallet loves a plot twist!",
                    "No single box can hold your vibe.",
                    "Spontaneous side quests kept the month fun."
                ],
                seed: data.deterministicSeed,
                salt: 20
            )
        }
    }

    // MARK: - Biggest Purchase Slide

    static func biggestPurchaseCaption(for data: RecapMonthData) -> String {
        guard let biggest = data.biggestExpense else {
            return "No big splurges this month — super chill!"
        }

        if biggest.shareOfMonthPercent >= 30 {
            return pick(
                from: [
                    "The headline act — \(biggest.shareOfMonthPercent)% of your month!",
                    "One main character moment: \(biggest.shareOfMonthPercent)% of spending.",
                    "Big milestone buy! Worth \(biggest.shareOfMonthPercent)% of \(data.monthName).",
                    "This single moment stole \(biggest.shareOfMonthPercent)% of the spotlight.",
                    "The undisputed MVP of your \(data.monthName) receipts."
                ],
                seed: data.deterministicSeed,
                salt: 21
            )
        }

        return pick(
            from: [
                "Your biggest single tap of \(data.monthName).",
                "Top receipt of the month — hope it was sulit!",
                "This one took the crown for biggest spend.",
                "Highlight purchase of \(data.monthName), unlocked!",
                "The standout buy in a well-spread month."
            ],
            seed: data.deterministicSeed,
            salt: 22
        )
    }

    // MARK: - Busiest Day & Weekday vs Weekend Slide

    static func busiestDayCaption(for data: RecapMonthData) -> String {
        if data.weekendSharePercent >= 50 {
            return pick(
                from: [
                    "Weekend energy! \(data.weekendSharePercent)% happened on Sat–Sun.",
                    "You save the fun for weekends — \(data.weekendSharePercent)% spent there!",
                    "Weekend warrior vibes all \(data.monthName) long.",
                    "Saturday and Sunday kept your wallet busy!",
                    "Weekdays stayed chill; weekends brought the action."
                ],
                seed: data.deterministicSeed,
                salt: 31
            )
        }

        return pick(
            from: [
                "Weekday hustle! \(data.weekdaySharePercent)% happened Mon–Fri.",
                "Your wallet clocks in Monday to Friday too!",
                "Most action happened on busy weekdays (\(data.weekdaySharePercent)%).",
                "Weekdays did the heavy lifting this \(data.monthName).",
                "Steady weekday flow, chill weekends. Nice balance!"
            ],
            seed: data.deterministicSeed,
            salt: 32
        )
    }

    // MARK: - Money In vs Money Out Slide

    static func moneyFlowCaption(for data: RecapMonthData) -> String {
        if data.netAmount > .zero {
            return pick(
                from: [
                    "More came in than went out. Solid month!",
                    "You finished \(data.monthName) in the green. Nice!",
                    "Positive net flow — your future self approves!",
                    "Extra pesos left over. Ipon mode activated!",
                    "Income beat spending this month. Galing!"
                ],
                seed: data.deterministicSeed,
                salt: 41
            )
        } else if data.netAmount < .zero {
            return pick(
                from: [
                    "You dipped into saved funds — that's what buffers are for.",
                    "A heavier spend month, and now you see the full picture.",
                    "Outflow led this month — next month is a fresh slate!",
                    "Big month for expenses; awareness is already a win.",
                    "You tracked every peso even on a busy month!"
                ],
                seed: data.deterministicSeed,
                salt: 42
            )
        }

        return pick(
            from: [
                "Money in matched money out — perfectly balanced!",
                "Right on the line: calm and even this month.",
                "Zero drift — every peso had a clear job.",
                "Balanced to the peso. Clean month!",
                "Even keel all \(data.monthName) long."
            ],
            seed: data.deterministicSeed,
            salt: 43
        )
    }

    // MARK: - Logging Streak Slide

    static func streakCaption(for data: RecapMonthData) -> String {
        if data.loggingStreakDays >= 7 {
            return pick(
                from: [
                    "\(data.loggingStreakDays) days straight! Unstoppable tracking habit.",
                    "A \(data.loggingStreakDays)-day streak? Certified budget pro!",
                    "Consistency unlocked — \(data.loggingStreakDays) days in a row!",
                    "Look at that \(data.loggingStreakDays)-day run. Sipag mag-log!",
                    "\(data.loggingStreakDays) consecutive days of knowing your numbers!"
                ],
                seed: data.deterministicSeed,
                salt: 51
            )
        } else if data.loggingStreakDays >= 3 {
            return pick(
                from: [
                    "\(data.loggingStreakDays) days in a row — building a real habit!",
                    "Nice rhythm! \(data.loggingStreakDays) straight days logged.",
                    "Steady check-ins — \(data.loggingStreakDays) days back-to-back.",
                    "Small daily taps add up fast. Keep going!",
                    "You showed up \(data.loggingStreakDays) days straight. Solid!"
                ],
                seed: data.deterministicSeed,
                salt: 52
            )
        }

        return pick(
            from: [
                "Every logged entry counts — you showed up!",
                "\(data.transactionCount) entries tracked with zero stress.",
                "Progress over perfection — great start this month!",
                "You kept tabs on your pesos when it mattered.",
                "Simple check-ins still tell a clear story!"
            ],
            seed: data.deterministicSeed,
            salt: 53
        )
    }

    // MARK: - Final Share Slide & Share Card Phrase

    static func shareSlideCaption(for data: RecapMonthData) -> String {
        pick(
            from: [
                "That's your \(data.monthName)! Share it your way.",
                "Proud of your tracking? Save your recap card!",
                "Another month tracked. Hide amounts anytime before sharing.",
                "Here's to an even smoother month ahead!",
                "Your \(data.monthName) highlight card is ready to go."
            ],
            seed: data.deterministicSeed,
            salt: 61
        )
    }

    static func hiddenAmountSharePhrase(for data: RecapMonthData) -> String {
        if let top = data.topCategories.first {
            return "\(top.category.displayName) took \(top.percentage)% of my spending"
        }
        return "Tracked \(data.transactionCount) moments in \(data.monthName)"
    }

    // MARK: - Deterministic Picker

    private static func pick(from variants: [String], seed: Int, salt: Int) -> String {
        guard !variants.isEmpty else { return "" }
        let combined = abs((seed &* 37) &+ (salt &* 17))
        return variants[combined % variants.count]
    }
}
