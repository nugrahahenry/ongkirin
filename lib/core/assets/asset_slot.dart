class AssetSlotIds {
  static const brandWordmark = 'brand.wordmark';
  static const brandMark = 'brand.mark';
  static const brandMono = 'brand.mono';
  static const heroHome = 'hero.home';
  static const heroSupply = 'hero.supply';
  static const rinWelcome = 'rin.welcome';
  static const rinPacking = 'rin.packing';
  static const rinAccount = 'rin.account';
  static const rinAuth = 'rin.auth';
  static const rinEmpty = 'rin.empty';
  static const rinOffline = 'rin.offline';
  static const rinPaymentPending = 'rin.payment_pending';
  static const rinPaymentSuccess = 'rin.payment_success';
  static const rinPaymentFailed = 'rin.payment_failed';
  static const rinPaymentExpired = 'rin.payment_expired';
  static const brandAppIcon = 'brand.app_icon';
  static const brandFavicon = 'brand.favicon';
  static const campaignSellerEssentials = 'campaign.seller_essentials';
  static const campaignGiftCollection = 'campaign.gift_collection';
  static const campaignBundling = 'campaign.bundling';
  static const campaignRestock = 'campaign.restock';
  static const categoryKemasan = 'category.kemasan';
  static const categoryPelindung = 'category.pelindung';
  static const categoryPerekat = 'category.perekat';
  static const categoryAlatSeller = 'category.alat_seller';
  static const categoryLabelBranding = 'category.label_branding';
  static const categoryGiftHampers = 'category.gift_hampers';
  static const categoryPaketBundling = 'category.paket_bundling';

  static final known = Set<String>.unmodifiable({
    brandWordmark,
    brandMark,
    brandMono,
    brandAppIcon,
    brandFavicon,
    heroHome,
    heroSupply,
    rinWelcome,
    rinPacking,
    rinAccount,
    rinAuth,
    rinEmpty,
    rinOffline,
    rinPaymentPending,
    rinPaymentSuccess,
    rinPaymentFailed,
    rinPaymentExpired,
    campaignSellerEssentials,
    campaignGiftCollection,
    campaignBundling,
    campaignRestock,
    categoryKemasan,
    categoryPelindung,
    categoryPerekat,
    categoryAlatSeller,
    categoryLabelBranding,
    categoryGiftHampers,
    categoryPaketBundling,
    for (var index = 1; index <= 30; index++)
      'photo.PKG-${index.toString().padLeft(3, '0')}',
  });

  const AssetSlotIds._();
}
