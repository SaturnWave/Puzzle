using System;

namespace Puzzle.Meta
{
    /// <summary>
    /// How an attempt to buy something ended. Closed set. Only <see cref="Bought"/> carries a wallet: after every
    /// other ending the player's wallet is the one they had.
    /// </summary>
    public abstract record Purchase
    {
        private Purchase()
        {
        }

        /// <summary>Paid for and received: the wallet after it.</summary>
        public sealed record Bought(Wallet Wallet) : Purchase;

        /// <summary>The coins do not cover the price; <paramref name="Missing"/> is what the player lacks.</summary>
        public sealed record NotEnoughCoins(Coins Missing) : Purchase;

        /// <summary>
        /// The one place coins are taken for something: when they cover <paramref name="price"/>, the price leaves
        /// the wallet and <paramref name="received"/> puts what was bought into it; otherwise nothing is touched.
        /// </summary>
        internal static Purchase For(Coins price, Wallet wallet, Func<Wallet, Wallet> received)
        {
            if (!wallet.Coins.Covers(price))
            {
                return new NotEnoughCoins(wallet.Coins.ShortOf(price));
            }

            return new Bought(received(wallet.WithCoins(wallet.Coins.Less(price))));
        }
    }

    /// <summary>
    /// How watching an ad for something ended. Closed set. The rule is asked once the ad was watched to its end;
    /// showing the ad is the client's business.
    /// </summary>
    public abstract record AdOutcome
    {
        private AdOutcome()
        {
        }

        /// <summary>The ad is counted for its day and what it paid for is given: the wallet after it.</summary>
        public sealed record Rewarded(Wallet Wallet) : AdOutcome;

        /// <summary>The day's ads for this are used up; nothing changed.</summary>
        public sealed record NoneLeftToday : AdOutcome;
    }

    /// <summary>Where an ad comes from (the settings' build.ads). Closed set.</summary>
    public enum AdSource
    {
        /// <summary>A card stands in for the ad: nothing is advertised and nobody is paid. The allowances count as if it were one.</summary>
        Simulated,

        /// <summary>Nowhere: the build shows no ad, so its rules let none pay for anything and the game offers none.</summary>
        None,
    }

    /// <summary>Whether the game sells anything for real money (the settings' build.realMoneyPurchases). Closed set.</summary>
    public enum RealMoneySales
    {
        /// <summary>A test build: nothing is sold for money; the store's coin packs are shown and cannot be bought.</summary>
        NotAvailable,

        /// <summary>The store's products are sold through the platform's own store (Google Play, the App Store), which takes the money.</summary>
        ThroughTheStore,

        /// <summary>
        /// A store build that sells nothing for money yet: the store's coin packs are shown as coming and cannot be
        /// bought, and the platform's store is never asked. Everything else is the store build's: the production cloud,
        /// no tester mode, no "test version" on the entry page (the owner's decision of 2026-11-02: purchases come with a
        /// later version).
        /// </summary>
        ComingSoon,
    }
}
