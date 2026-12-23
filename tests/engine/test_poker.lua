-- Tests for src/engine/poker.lua
local poker = require("src.engine.poker")

return function(T)
    T.group("poker.lua")

    local c = T.card

    T.test("all 12 hand types + Royal Flush displayName vs Straight Flush", function()
        -- Flush Five
        local r = poker.evaluateHand({
            c("hearts", 14), c("hearts", 14), c("hearts", 14), c("hearts", 14), c("hearts", 14),
        })
        T.eq(r.type, "flush_five")
        T.eq(r.displayName, "Flush Five")
        T.eq(#r.scoringCardIds, 5)

        -- Flush House
        r = poker.evaluateHand({
            c("spades", 13), c("spades", 13), c("spades", 13), c("spades", 2), c("spades", 2),
        })
        T.eq(r.type, "flush_house")
        T.eq(r.displayName, "Flush House")
        T.eq(#r.scoringCardIds, 5)

        -- Five of a Kind
        r = poker.evaluateHand({
            c("hearts", 7), c("spades", 7), c("clubs", 7), c("diamonds", 7), c("hearts", 7),
        })
        T.eq(r.type, "five_of_a_kind")
        T.eq(#r.scoringCardIds, 5)

        -- Royal Flush
        r = poker.evaluateHand({
            c("spades", 10), c("spades", 11), c("spades", 12), c("spades", 13), c("spades", 14),
        })
        T.eq(r.type, "straight_flush")
        T.eq(r.displayName, "Royal Flush")
        T.eq(#r.scoringCardIds, 5)

        -- Regular Straight Flush
        r = poker.evaluateHand({
            c("clubs", 5), c("clubs", 6), c("clubs", 7), c("clubs", 8), c("clubs", 9),
        })
        T.eq(r.type, "straight_flush")
        T.eq(r.displayName, "Straight Flush")
        T.eq(#r.scoringCardIds, 5)

        -- Four of a Kind
        r = poker.evaluateHand({
            c("hearts", 9), c("spades", 9), c("clubs", 9), c("diamonds", 9), c("hearts", 3),
        })
        T.eq(r.type, "four_of_a_kind")
        T.eq(#r.scoringCardIds, 4)

        -- Full House
        r = poker.evaluateHand({
            c("hearts", 8), c("spades", 8), c("clubs", 8), c("diamonds", 4), c("hearts", 4),
        })
        T.eq(r.type, "full_house")
        T.eq(#r.scoringCardIds, 5)

        -- Flush
        r = poker.evaluateHand({
            c("diamonds", 2), c("diamonds", 5), c("diamonds", 7), c("diamonds", 10), c("diamonds", 13),
        })
        T.eq(r.type, "flush")
        T.eq(#r.scoringCardIds, 5)

        -- Straight
        r = poker.evaluateHand({
            c("hearts", 4), c("spades", 5), c("clubs", 6), c("diamonds", 7), c("hearts", 8),
        })
        T.eq(r.type, "straight")
        T.eq(#r.scoringCardIds, 5)

        -- Three of a Kind
        r = poker.evaluateHand({
            c("hearts", 6), c("spades", 6), c("clubs", 6), c("diamonds", 2), c("hearts", 11),
        })
        T.eq(r.type, "three_of_a_kind")
        T.eq(#r.scoringCardIds, 3)

        -- Two Pair
        r = poker.evaluateHand({
            c("hearts", 5), c("spades", 5), c("clubs", 9), c("diamonds", 9), c("hearts", 14),
        })
        T.eq(r.type, "two_pair")
        T.eq(#r.scoringCardIds, 4)

        -- Pair
        r = poker.evaluateHand({
            c("hearts", 10), c("spades", 10), c("clubs", 3), c("diamonds", 7), c("hearts", 12),
        })
        T.eq(r.type, "pair")
        T.eq(#r.scoringCardIds, 2)

        -- High Card
        r = poker.evaluateHand({
            c("hearts", 2), c("spades", 5), c("clubs", 9), c("diamonds", 11), c("hearts", 14),
        })
        T.eq(r.type, "high_card")
        T.eq(#r.scoringCardIds, 1)
    end)

    T.test("Ace-low wheel (A-2-3-4-5) and Ace-high (10-J-Q-K-A)", function()
        local wheel = poker.evaluateHand({
            c("hearts", 14), c("spades", 2), c("clubs", 3), c("diamonds", 4), c("hearts", 5),
        })
        T.eq(wheel.type, "straight")
        T.eq(#wheel.scoringCardIds, 5)

        local broadway = poker.evaluateHand({
            c("hearts", 10), c("spades", 11), c("clubs", 12), c("diamonds", 13), c("hearts", 14),
        })
        T.eq(broadway.type, "straight")
        T.eq(#broadway.scoringCardIds, 5)

        -- Wrap-around K-A-2-3-4 is NOT a straight
        local wrap = poker.evaluateHand({
            c("hearts", 13), c("spades", 14), c("clubs", 2), c("diamonds", 3), c("hearts", 4),
        })
        T.eq(wrap.type, "high_card")
    end)

    T.test("scoring card selection order is left-to-right play order", function()
        local c1 = c("hearts", 2, { id = "c1" })
        local c2 = c("spades", 9, { id = "c2" })
        local c3 = c("clubs", 14, { id = "c3" })
        local c4 = c("diamonds", 9, { id = "c4" })
        local c5 = c("hearts", 4, { id = "c5" })
        local r = poker.evaluateHand({ c1, c2, c3, c4, c5 })
        T.eq(r.type, "pair")
        T.deepEq(r.scoringCardIds, { "c2", "c4" })

        -- High Card picks single highest card
        local h = poker.evaluateHand({
            c("hearts", 3, { id = "h1" }),
            c("clubs", 12, { id = "h2" }),
            c("spades", 7, { id = "h3" }),
        })
        T.eq(h.type, "high_card")
        T.deepEq(h.scoringCardIds, { "h2" })

        -- Two Pair preserves left-to-right order across both pairs
        local tp = poker.evaluateHand({
            c("hearts", 11, { id = "p1" }),
            c("clubs", 4, { id = "p2" }),
            c("diamonds", 13, { id = "p3" }),
            c("spades", 4, { id = "p4" }),
            c("clubs", 11, { id = "p5" }),
        })
        T.eq(tp.type, "two_pair")
        T.deepEq(tp.scoringCardIds, { "p1", "p2", "p4", "p5" })
    end)

    T.test("Stone cards always score, have no rank/suit, all-Stone is High Card", function()
        local s1 = c("hearts", 14, { id = "s1", enhancement = "stone" })
        local s2 = c("spades", 14, { id = "s2", enhancement = "stone" })
        local s3 = c("clubs", 14, { id = "s3", enhancement = "stone" })
        local r = poker.evaluateHand({ s1, s2, s3 })
        T.eq(r.type, "high_card")
        T.deepEq(r.scoringCardIds, { "s1", "s2", "s3" })
        T.eq(poker.cardMatchesSuit(s1, "hearts", false), false)
        T.eq(poker.isFaceCard(s1, true), false)
        T.eq(poker.getCardBaseChips(s1), 50)

        -- Mixed pair + stone card -> stone still scores
        local mp = poker.evaluateHand({
            c("hearts", 5, { id = "m1" }),
            c("spades", 5, { id = "m2" }),
            c("clubs", 9, { id = "m3" }),
            c("diamonds", 2, { id = "m4", enhancement = "stone" }),
        })
        T.eq(mp.type, "pair")
        T.deepEq(mp.scoringCardIds, { "m1", "m2", "m4" })
    end)

    T.test("Wild cards count as any suit unless debuffed", function()
        local wildOk = c("hearts", 9, { id = "w1", enhancement = "wild" })
        T.eq(poker.cardMatchesSuit(wildOk, "spades", false), true)
        local r1 = poker.evaluateHand({
            wildOk, c("spades", 2), c("spades", 5), c("spades", 7), c("spades", 13),
        })
        T.eq(r1.type, "flush")

        local wildDebuff = c("hearts", 9, { id = "w2", enhancement = "wild", debuffed = true })
        T.eq(poker.cardMatchesSuit(wildDebuff, "spades", false), false)
        local r2 = poker.evaluateHand({
            wildDebuff, c("spades", 2), c("spades", 5), c("spades", 7), c("spades", 13),
        })
        T.eq(r2.type, "high_card")
    end)

    T.test("fourFingers enables 4-card Flush, Straight, and Straight Flush", function()
        local f = poker.evaluateHand({
            c("hearts", 2), c("hearts", 5), c("hearts", 9), c("hearts", 13),
        }, { fourFingers = true })
        T.eq(f.type, "flush")

        local s = poker.evaluateHand({
            c("hearts", 4), c("spades", 5), c("clubs", 6), c("diamonds", 7),
        }, { fourFingers = true })
        T.eq(s.type, "straight")

        local sf = poker.evaluateHand({
            c("clubs", 6), c("clubs", 7), c("clubs", 8), c("clubs", 9), c("diamonds", 2),
        }, { fourFingers = true })
        T.eq(sf.type, "straight_flush")
        T.eq(#sf.scoringCardIds, 4)

        local rf = poker.evaluateHand({
            c("spades", 11), c("spades", 12), c("spades", 13), c("spades", 14),
        }, { fourFingers = true })
        T.eq(rf.type, "straight_flush")
        T.eq(rf.displayName, "Royal Flush")

        -- Duplicate rank in a 4-card straight scores only 4 unique rank cards
        local dup = poker.evaluateHand({
            c("hearts", 5), c("spades", 6), c("clubs", 7), c("diamonds", 8), c("hearts", 8),
        }, { fourFingers = true })
        T.eq(dup.type, "straight")
        T.eq(#dup.scoringCardIds, 4)
    end)

    T.test("shortcut allows 1-rank gaps in straights", function()
        local r = poker.evaluateHand({
            c("hearts", 2), c("spades", 4), c("clubs", 6), c("diamonds", 8), c("hearts", 10),
        }, { shortcut = true })
        T.eq(r.type, "straight")

        -- 2-rank gap (diff 3) should NOT form a straight
        local bad = poker.evaluateHand({
            c("hearts", 2), c("spades", 5), c("clubs", 7), c("diamonds", 9), c("hearts", 11),
        }, { shortcut = true })
        T.eq(bad.type, "high_card")
    end)

    T.test("smeared pairs H/D and S/C suits", function()
        local rRed = poker.evaluateHand({
            c("hearts", 2), c("diamonds", 5), c("hearts", 8), c("diamonds", 10), c("hearts", 13),
        }, { smeared = true })
        T.eq(rRed.type, "flush")

        local rBlack = poker.evaluateHand({
            c("spades", 3), c("clubs", 4), c("spades", 7), c("clubs", 9), c("spades", 12),
        }, { smeared = true })
        T.eq(rBlack.type, "flush")

        local rMixed = poker.evaluateHand({
            c("hearts", 2), c("diamonds", 5), c("hearts", 8), c("spades", 10), c("hearts", 13),
        }, { smeared = true })
        T.eq(rMixed.type, "high_card")
    end)

    T.test("splash scores all played cards", function()
        local r = poker.evaluateHand({
            c("hearts", 2, { id = "a" }),
            c("spades", 5, { id = "b" }),
            c("clubs", 9, { id = "c" }),
            c("diamonds", 11, { id = "d" }),
            c("hearts", 14, { id = "e" }),
        }, { splash = true })
        T.eq(r.type, "high_card")
        T.deepEq(r.scoringCardIds, { "a", "b", "c", "d", "e" })
    end)

    T.test("pareidolia treats all non-stone cards as face cards", function()
        T.eq(poker.isFaceCard(c("hearts", 2), false), false)
        T.eq(poker.isFaceCard(c("hearts", 2), true), true)
        T.eq(poker.isFaceCard(c("hearts", 14), true), true)
        T.eq(poker.isFaceCard(c("hearts", 11), false), true)
        T.eq(poker.isFaceCard(c("hearts", 12), false), true)
        T.eq(poker.isFaceCard(c("hearts", 13), false), true)
        T.eq(poker.isFaceCard(c("hearts", 2, { enhancement = "stone" }), true), false)
    end)
end
