import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';

import '../services/locale_provider.dart';
import '../services/font_size_provider.dart';
import '../services/user_preferences_service.dart';
import '../widgets/drag_scroll_row.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/top_banner_widget.dart';
import 'login_page.dart';

import '../services/local_savings_service.dart';

enum _DealSort { best, priceLow, expiring, store }

class LocalSavingsPage extends StatefulWidget {
  const LocalSavingsPage({super.key});

  @override
  State<LocalSavingsPage> createState() => _LocalSavingsPageState();
}

class _LocalSavingsPageState extends State<LocalSavingsPage> {
  String _selectedCategory = 'All';
  String _selectedStore = 'All';
  String _searchText = '';
  bool _verifiedOnly = false;
  bool _hideExpired = true;
  bool _myStoresOnly = false;
  bool _watchlistOnly = false;
  bool _savedOnly = false;
  bool _groupByStore = false;
  double? _maxPrice;
  _DealSort _sort = _DealSort.best;
  bool _bestDealsExpanded = false;
  bool _prefsApplied = false;

  final LocalSavingsService _localSavingsService = LocalSavingsService();

  late Future<List<LocalDeal>> _dealsFuture;

  @override
  void initState() {
    super.initState();
    _dealsFuture = _localSavingsService.fetchDeals();
  }

  String _categoryLabel(BuildContext context, String category) {
    final l = AppLocalizations.of(context)!;
    switch (category) {
      case 'All':
        return l.filterAll;
      case 'Chicken':
        return l.categoryChicken;
      case 'Beef':
        return l.categoryBeef;
      case 'Pork':
        return l.categoryPork;
      case 'Fish':
        return l.categoryFish;
      case 'Breakfast':
        return l.categoryBreakfast;
      case 'Dairy':
        return l.categoryDairy;
      case 'Bakery':
        return l.categoryBakery;
      case 'Produce':
        return l.categoryProduce;
      case 'Pantry':
        return l.categoryPantry;
      case 'Snacks':
        return l.categorySnacks;
      case 'Beverages':
        return l.categoryBeverages;
      case 'Other':
        return l.categoryOther;
      default:
        return category;
    }
  }

  String _sortLabel(BuildContext context, _DealSort sort) {
    final l = AppLocalizations.of(context)!;
    switch (sort) {
      case _DealSort.best:
        return l.sortBestSavings;
      case _DealSort.priceLow:
        return l.sortLowestPrice;
      case _DealSort.expiring:
        return l.sortEndingSoonest;
      case _DealSort.store:
        return l.sortStoreAZ;
    }
  }

  // Sorts null values last.
  int _compareNullable<T extends Comparable>(T? a, T? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  void _sortDeals(List<LocalDeal> deals) {
    switch (_sort) {
      case _DealSort.best:
        deals.sort((a, b) {
          if (a.hasVerifiedSavings && !b.hasVerifiedSavings) return -1;
          if (!a.hasVerifiedSavings && b.hasVerifiedSavings) return 1;
          return b.percentSaved.compareTo(a.percentSaved);
        });
        break;
      case _DealSort.priceLow:
        deals.sort((a, b) => _compareNullable(a.salePrice, b.salePrice));
        break;
      case _DealSort.expiring:
        deals.sort((a, b) => _compareNullable(a.validUntil, b.validUntil));
        break;
      case _DealSort.store:
        deals.sort((a, b) {
          final byStore = a.store.toLowerCase().compareTo(
            b.store.toLowerCase(),
          );
          if (byStore != 0) return byStore;
          return a.item.toLowerCase().compareTo(b.item.toLowerCase());
        });
        break;
    }
  }

  Future<void> _refreshDeals() async {
    setState(() {
      _dealsFuture = _localSavingsService.fetchDeals();
    });

    await _dealsFuture;
  }

  void _openPersonalizeSheet(
    BuildContext context,
    UserPreferencesService prefs,
    List<String> allStores,
  ) {
    if (!prefs.isSignedIn) {
      promptSignInForPersonalization(
        context,
        featureName: AppLocalizations.of(context)!.groceryFeatureAll,
      );
      return;
    }

    final keywordController = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final l = AppLocalizations.of(sheetContext)!;
            final livePrefs = sheetContext.watch<UserPreferencesService>();
            final favStores = livePrefs.favoriteStores;
            final watchlist = livePrefs.watchlistKeywords;

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.82,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l.personalizeGroceryDeals,
                      style: Theme.of(sheetContext).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l.savedAndSynced,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l.myFavoriteStores,
                      style: Theme.of(sheetContext).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: allStores.map((store) {
                        final selected = favStores.contains(store);
                        return FilterChip(
                          label: Text(store),
                          selected: selected,
                          selectedColor: const Color(0xFFA8D9D2),
                          onSelected: (_) {
                            livePrefs.toggleFavoriteStore(store);
                            setSheetState(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      l.watchlistKeywords,
                      style: Theme.of(sheetContext).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: keywordController,
                            decoration: InputDecoration(
                              hintText: l.watchlistHint,
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                            onSubmitted: (value) {
                              livePrefs.addWatchlistKeyword(value);
                              keywordController.clear();
                              setSheetState(() {});
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            livePrefs.addWatchlistKeyword(
                              keywordController.text,
                            );
                            keywordController.clear();
                            setSheetState(() {});
                          },
                          child: Text(l.addButton),
                        ),
                      ],
                    ),
                    if (watchlist.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: watchlist.map((kw) {
                          return InputChip(
                            label: Text(kw),
                            onDeleted: () {
                              livePrefs.removeWatchlistKeyword(kw);
                              setSheetState(() {});
                            },
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.hideExpiredDefault),
                      value: livePrefs.groceriesHideExpired,
                      onChanged: (value) {
                        livePrefs.updateGroceries({'hideExpired': value});
                        setState(() => _hideExpired = value);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.groupByStoreDefault),
                      value: livePrefs.groceriesGroupByStore,
                      onChanged: (value) {
                        livePrefs.updateGroceries({'groupByStore': value});
                        setState(() => _groupByStore = value);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final localeProvider = Provider.of<LocaleProvider>(context, listen: false);
    final fontSizeProvider = Provider.of<FontSizeProvider>(
      context,
      listen: false,
    );
    final prefs = context.watch<UserPreferencesService>();

    if (!_prefsApplied && prefs.isSignedIn && !prefs.isLoading) {
      _prefsApplied = true;
      _verifiedOnly = prefs.groceriesVerifiedOnly;
      _hideExpired = prefs.groceriesHideExpired;
      _groupByStore = prefs.groceriesGroupByStore;
      _maxPrice = prefs.groceriesMaxPrice;
      final defaultSort = prefs.groceriesDefaultSort;
      _sort = _DealSort.values.firstWhere(
        (s) => s.name == defaultSort,
        orElse: () => _DealSort.best,
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7F4),
      appBar: TopBannerWidget(
        title: t.localSavings,
        fontScale: fontSizeProvider.scaleFactor,
        onLanguageChanged: (locale) {
          localeProvider.setLocale(locale);
        },
        onFontScaleChanged: (scale) {
          fontSizeProvider.setScaleFactor(scale);
        },
        onRefresh: _refreshDeals,
        onSignInPressed: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const LoginPage()));
        },
      ),
      body: FutureBuilder<List<LocalDeal>>(
        future: _dealsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SelectableText(
                  AppLocalizations.of(
                    context,
                  )!.localSavingsCouldNotUpdate(snapshot.error.toString()),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 19),
                ),
              ),
            );
          }

          final allDeals = (snapshot.data ?? []).where((deal) {
            return deal.priceLabel.trim().isNotEmpty && !deal.isLiquorStore;
          }).toList();

          // Which options exist at all (stable, from the full data set).
          final categoriesPresent = allDeals.map((d) => d.category).toSet();
          final storesPresent = allDeals.map((d) => d.store).toSet();

          final searchTokens = _searchText
              .trim()
              .toLowerCase()
              .split(RegExp(r'\s+'))
              .where((t) => t.isNotEmpty)
              .toList();
          final favStores = prefs.favoriteStores;
          final watchlist = prefs.watchlistKeywords
              .map((k) => k.toLowerCase())
              .toList();
          final savedKeys = prefs.bookmarkedDealKeys.toSet();
          final now = DateTime.now();

          String dealKeyFor(LocalDeal deal) =>
              UserPreferencesService.dealKey(deal.store, deal.item, deal.units);

          // Filters that always apply, regardless of chip selection.
          bool matchesCommon(LocalDeal deal) {
            if (_hideExpired &&
                deal.validUntil != null &&
                now.isAfter(deal.validUntil!)) {
              return false;
            }
            if (_verifiedOnly && !deal.hasVerifiedSavings) return false;
            if (_maxPrice != null &&
                (deal.salePrice == null || deal.salePrice! > _maxPrice!)) {
              return false;
            }
            if (_myStoresOnly &&
                favStores.isNotEmpty &&
                !favStores.contains(deal.store)) {
              return false;
            }
            if (_watchlistOnly && watchlist.isNotEmpty) {
              final haystack =
                  '${deal.item} ${deal.keyword} ${deal.productDescription} ${deal.category}'
                      .toLowerCase();
              if (!watchlist.any((kw) => haystack.contains(kw))) {
                return false;
              }
            }
            if (_savedOnly && !savedKeys.contains(dealKeyFor(deal))) {
              return false;
            }

            if (searchTokens.isEmpty) return true;

            final searchable =
                '${deal.store} ${deal.item} ${deal.category} ${deal.keyword} ${deal.productDescription}'
                    .toLowerCase();
            return searchTokens.every((token) => searchable.contains(token));
          }

          bool matchesCategory(LocalDeal deal) =>
              _selectedCategory == 'All' || deal.category == _selectedCategory;

          bool matchesStore(LocalDeal deal) =>
              _selectedStore == 'All' || deal.store == _selectedStore;

          // Category counts respect the store filter; store counts respect
          // the category filter. Each chip count equals the list length you
          // get by tapping it.
          final categoryFacetDeals = allDeals.where(
            (d) => matchesCommon(d) && matchesStore(d),
          );
          final storeFacetDeals = allDeals.where(
            (d) => matchesCommon(d) && matchesCategory(d),
          );

          final categoryCounts = <String, int>{};
          for (final deal in categoryFacetDeals) {
            categoryCounts[deal.category] =
                (categoryCounts[deal.category] ?? 0) + 1;
          }

          final storeCounts = <String, int>{};
          for (final deal in storeFacetDeals) {
            storeCounts[deal.store] = (storeCounts[deal.store] ?? 0) + 1;
          }

          final categoryAllCount = categoryFacetDeals.length;
          final storeAllCount = storeFacetDeals.length;

          // Sort chips by live count, highest first; ties alphabetical.
          final sortedCategories = categoriesPresent.toList()
            ..sort((a, b) {
              final byCount = (categoryCounts[b] ?? 0).compareTo(
                categoryCounts[a] ?? 0,
              );
              if (byCount != 0) return byCount;
              return a.toLowerCase().compareTo(b.toLowerCase());
            });

          final sortedStores = storesPresent.toList()
            ..sort((a, b) {
              final byCount = (storeCounts[b] ?? 0).compareTo(
                storeCounts[a] ?? 0,
              );
              if (byCount != 0) return byCount;
              return a.toLowerCase().compareTo(b.toLowerCase());
            });

          final categoryOptions = ['All', ...sortedCategories];
          final storeOptions = ['All', ...sortedStores];

          final selectedCategory = categoryOptions.contains(_selectedCategory)
              ? _selectedCategory
              : 'All';
          final selectedStore = storeOptions.contains(_selectedStore)
              ? _selectedStore
              : 'All';

          final filteredDeals = allDeals
              .where(
                (d) =>
                    matchesCommon(d) && matchesCategory(d) && matchesStore(d),
              )
              .toList();

          _sortDeals(filteredDeals);

          final featuredDeals =
              allDeals.where((deal) => deal.hasVerifiedSavings).toList()
                ..sort((a, b) => b.percentSaved.compareTo(a.percentSaved));

          // --- FIXED HEADER: search + filters always visible ---
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppLocalizations.of(context)!.saveOnGroceriesTitle,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: const Color(0xFF092C4C),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 26,
                                ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _openPersonalizeSheet(
                            context,
                            prefs,
                            storesPresent.toList()..sort(),
                          ),
                          icon: Icon(
                            prefs.isSignedIn ? Icons.tune : Icons.lock_outline,
                            size: 18,
                          ),
                          label: Text(
                            prefs.isSignedIn ? t.personalize : t.signInToSave,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppLocalizations.of(context)!.liveDealsSubtitle,
                      style: TextStyle(
                        color: Colors.grey.shade800,
                        fontSize: 18,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (value) {
                        setState(() {
                          _searchText = value;
                        });
                      },
                      style: const TextStyle(fontSize: 19),
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(
                          context,
                        )!.searchByProductOrStore,
                        hintStyle: TextStyle(
                          fontSize: 19,
                          color: Colors.grey.shade600,
                        ),
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // --- CATEGORY CHIPS (sorted by count) ---
                    DragScrollRow(
                      children: categoryOptions.map((category) {
                        final count = category == 'All'
                            ? categoryAllCount
                            : categoryCounts[category] ?? 0;
                        final isSelected = selectedCategory == category;

                        return ChoiceChip(
                          label: Text(
                            '${_categoryLabel(context, category)} ($count)',
                            style: const TextStyle(fontSize: 18),
                          ),
                          selected: isSelected,
                          selectedColor: const Color(0xFFA8D9D2),
                          onSelected: (count == 0 && !isSelected)
                              ? null
                              : (_) {
                                  setState(() {
                                    _selectedCategory = category;
                                  });
                                },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 4),

                    // --- STORE CHIPS with logos (sorted by count) ---
                    if (storeOptions.length > 2) ...[
                      DragScrollRow(
                        children: storeOptions.map((store) {
                          final count = store == 'All'
                              ? storeAllCount
                              : storeCounts[store] ?? 0;
                          final isSelected = selectedStore == store;

                          return _StoreChip(
                            store: store,
                            count: count,
                            isSelected: isSelected,
                            enabled: count > 0 || isSelected,
                            onSelected: (_) {
                              setState(() {
                                _selectedStore = store;
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 4),
                    ],

                    // --- SORT + VERIFIED ONLY ---
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              t.sortBy,
                              style: TextStyle(
                                color: Colors.grey.shade800,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            DropdownButton<_DealSort>(
                              value: _sort,
                              underline: const SizedBox.shrink(),
                              items: _DealSort.values.map((sort) {
                                return DropdownMenuItem<_DealSort>(
                                  value: sort,
                                  child: Text(
                                    _sortLabel(context, sort),
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() {
                                  _sort = value;
                                });
                              },
                            ),
                          ],
                        ),
                        FilterChip(
                          label: Text(
                            t.verifiedSavingsOnly,
                            style: const TextStyle(fontSize: 17),
                          ),
                          selected: _verifiedOnly,
                          selectedColor: const Color(0xFFA8D9D2),
                          onSelected: (value) {
                            setState(() {
                              _verifiedOnly = value;
                            });
                            if (prefs.isSignedIn) {
                              prefs.updateGroceries({'verifiedOnly': value});
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // --- PERSONALIZED & BUDGET QUICK CHIPS ---
                    DragScrollRow(
                      children: [
                        FilterChip(
                          avatar: Icon(
                            prefs.isSignedIn
                                ? Icons.storefront
                                : Icons.lock_outline,
                            size: 16,
                          ),
                          label: Text(
                            favStores.isEmpty
                                ? t.myStores
                                : '${t.myStores} (${favStores.length})',
                          ),
                          selected: _myStoresOnly,
                          selectedColor: const Color(0xFFD9E6F7),
                          onSelected: (value) {
                            if (!prefs.isSignedIn) {
                              promptSignInForPersonalization(
                                context,
                                featureName: t.groceryFeatureFavoriteStores,
                              );
                              return;
                            }
                            if (value && favStores.isEmpty) {
                              _openPersonalizeSheet(
                                context,
                                prefs,
                                storesPresent.toList()..sort(),
                              );
                              return;
                            }
                            setState(() => _myStoresOnly = value);
                          },
                        ),
                        FilterChip(
                          avatar: Icon(
                            prefs.isSignedIn
                                ? Icons.checklist
                                : Icons.lock_outline,
                            size: 16,
                          ),
                          label: Text(
                            watchlist.isEmpty
                                ? t.watchlist
                                : '${t.watchlist} (${watchlist.length})',
                          ),
                          selected: _watchlistOnly,
                          selectedColor: const Color(0xFFD9E6F7),
                          onSelected: (value) {
                            if (!prefs.isSignedIn) {
                              promptSignInForPersonalization(
                                context,
                                featureName: t.groceryFeatureWatchlist,
                              );
                              return;
                            }
                            if (value && watchlist.isEmpty) {
                              _openPersonalizeSheet(
                                context,
                                prefs,
                                storesPresent.toList()..sort(),
                              );
                              return;
                            }
                            setState(() => _watchlistOnly = value);
                          },
                        ),
                        FilterChip(
                          avatar: Icon(
                            prefs.isSignedIn ? Icons.star : Icons.lock_outline,
                            size: 16,
                          ),
                          label: Text(
                            t.savedCount(savedKeys.length.toString()),
                          ),
                          selected: _savedOnly,
                          selectedColor: const Color(0xFFFFF0C2),
                          onSelected: (value) {
                            if (!prefs.isSignedIn) {
                              promptSignInForPersonalization(
                                context,
                                featureName: t.groceryFeatureSavedDeals,
                              );
                              return;
                            }
                            setState(() => _savedOnly = value);
                          },
                        ),
                        FilterChip(
                          label: Text(t.underFiveDollars),
                          selected: _maxPrice == 5,
                          selectedColor: const Color(0xFFA8D9D2),
                          onSelected: (value) {
                            setState(() => _maxPrice = value ? 5 : null);
                          },
                        ),
                        FilterChip(
                          label: Text(t.underTenDollars),
                          selected: _maxPrice == 10,
                          selectedColor: const Color(0xFFA8D9D2),
                          onSelected: (value) {
                            setState(() => _maxPrice = value ? 10 : null);
                          },
                        ),
                        FilterChip(
                          label: Text(t.hideExpired),
                          selected: _hideExpired,
                          selectedColor: const Color(0xFFA8D9D2),
                          onSelected: (value) {
                            setState(() => _hideExpired = value);
                          },
                        ),
                        FilterChip(
                          avatar: const Icon(
                            Icons.view_agenda_outlined,
                            size: 16,
                          ),
                          label: Text(t.groupByStore),
                          selected: _groupByStore,
                          selectedColor: const Color(0xFFD9E6F7),
                          onSelected: (value) {
                            setState(() => _groupByStore = value);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ],
          );

          // --- SCROLLABLE RESULTS ---
          final results = RefreshIndicator(
            onRefresh: _refreshDeals,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                // --- BEST DEALS (expandable, collapsed by default) ---
                Card(
                  elevation: 0,
                  color: const Color(0xFFFFFFFF),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      // Always-visible header with toggle.
                      InkWell(
                        onTap: () {
                          setState(() {
                            _bestDealsExpanded = !_bestDealsExpanded;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.bestDealsThisWeek,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            color: const Color(0xFF092C4C),
                                            fontWeight: FontWeight.w800,
                                            fontSize: 22,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.rankedByVerifiedSavings,
                                      style: TextStyle(
                                        color: Colors.grey.shade800,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                _bestDealsExpanded
                                    ? Icons.keyboard_arrow_up
                                    : Icons.keyboard_arrow_down,
                                size: 30,
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Content only when expanded.
                      if (_bestDealsExpanded)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Column(
                            children: [
                              if (featuredDeals.isEmpty)
                                _EmptyDealsCard(
                                  message: AppLocalizations.of(
                                    context,
                                  )!.noVerifiedPriceReductions,
                                )
                              else
                                ...featuredDeals
                                    .take(5)
                                    .map(
                                      (deal) => _FeaturedDealCard(deal: deal),
                                    ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                _SectionTitle(
                  title: t.browseGroceryDeals,
                  subtitle: t.liveDealsShown(filteredDeals.length),
                ),
                const SizedBox(height: 12),

                if (filteredDeals.isEmpty)
                  _EmptyDealsCard(
                    message: AppLocalizations.of(context)!.noActiveDealsMatch,
                  )
                else if (_groupByStore)
                  ...() {
                    final grouped = <String, List<LocalDeal>>{};
                    for (final deal in filteredDeals) {
                      grouped.putIfAbsent(deal.store, () => []).add(deal);
                    }
                    final storeNames = grouped.keys.toList()..sort();
                    return [
                      for (final store in storeNames) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                          child: Text(
                            '$store (${grouped[store]!.length})',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF092C4C),
                                ),
                          ),
                        ),
                        ...grouped[store]!.map(
                          (deal) => _DealCard(
                            deal: deal,
                            isSaved: savedKeys.contains(dealKeyFor(deal)),
                            onToggleSave: () {
                              if (!prefs.isSignedIn) {
                                promptSignInForPersonalization(
                                  context,
                                  featureName: t.groceryFeatureSavedDeals,
                                );
                                return;
                              }
                              prefs.toggleBookmarkedDeal(dealKeyFor(deal));
                            },
                          ),
                        ),
                      ],
                    ];
                  }()
                else
                  ...filteredDeals.map(
                    (deal) => _DealCard(
                      deal: deal,
                      isSaved: savedKeys.contains(dealKeyFor(deal)),
                      onToggleSave: () {
                        if (!prefs.isSignedIn) {
                          promptSignInForPersonalization(
                            context,
                            featureName: t.groceryFeatureSavedDeals,
                          );
                          return;
                        }
                        prefs.toggleBookmarkedDeal(dealKeyFor(deal));
                      },
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.of(context)!.pricesTermsMayChange,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.4,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          );

          return Column(
            children: [
              header,
              Expanded(child: results),
            ],
          );
        },
      ),
    );
  }
}

String _storeLogoPath(String store) {
  final lower = store.toLowerCase();
  if (lower.contains('wholesale club')) {
    return 'assets/images/stores/wholesale_club.png';
  }
  return 'assets/images/stores/${lower.replaceAll(' ', '_')}.png';
}

String _localizedSavingsLabel(BuildContext context, LocalDeal deal) {
  final l = AppLocalizations.of(context)!;
  if (deal.hasVerifiedSavings) {
    return l.saveAmountPercentOff(
      deal.dollarSaved.toStringAsFixed(2),
      deal.percentSaved.toString(),
    );
  }
  return deal.savingsLabel;
}

String _localizedExpiryLabel(BuildContext context, LocalDeal deal) {
  final l = AppLocalizations.of(context)!;
  if (deal.validUntil == null) {
    return l.expiryDateUnavailable;
  }
  final local = deal.validUntil!.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return l.expiresOn('${months[local.month - 1]} ${local.day}');
}

class _StoreChip extends StatelessWidget {
  final String store;
  final int count;
  final bool isSelected;
  final bool enabled;
  final ValueChanged<bool> onSelected;

  const _StoreChip({
    required this.store,
    required this.count,
    required this.isSelected,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isAll = store == 'All';
    final logoPath = _storeLogoPath(store);

    return FilterChip(
      label: isAll
          ? Text(
              '${AppLocalizations.of(context)!.filterAll} ($count)',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: isSelected
                    ? const Color(0xFF092C4C)
                    : Colors.grey.shade800,
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  logoPath,
                  height: 44,
                  width: 72,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Icon(
                      Icons.storefront,
                      size: 38,
                      color: isSelected
                          ? const Color(0xFF092C4C)
                          : Colors.grey.shade700,
                    );
                  },
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? const Color(0xFF092C4C)
                        : Colors.grey.shade800,
                  ),
                ),
              ],
            ),
      selected: isSelected,
      selectedColor: const Color(0xFFD9E6F7),
      onSelected: enabled ? onSelected : null,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionTitle({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: const Color(0xFF092C4C),
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(color: Colors.grey.shade800, fontSize: 18),
        ),
      ],
    );
  }
}

class _FeaturedDealCard extends StatelessWidget {
  final LocalDeal deal;

  const _FeaturedDealCard({required this.deal});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: const Color(0xFFFFFFFF),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                deal.imagePath,
                width: 110,
                height: 110,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 110,
                    height: 110,
                    color: deal.accentColor.withValues(alpha: 0.12),
                    child: Icon(
                      Icons.local_offer_outlined,
                      color: deal.accentColor,
                      size: 32,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        _storeLogoPath(deal.store),
                        height: 48,
                        width: 84,
                        fit: BoxFit.contain,
                        alignment: Alignment.centerLeft,
                        errorBuilder: (context, error, stackTrace) {
                          return SizedBox(
                            width: 84,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Icon(
                                Icons.storefront,
                                size: 40,
                                color: deal.accentColor,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          deal.store,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: deal.accentColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    deal.item,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 20,
                      color: Color(0xFF172033),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _PriceAndUnits(deal: deal),
                  if (deal.regularPrice != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      AppLocalizations.of(context)!.regularPriceValue(
                        deal.regularPrice!.toStringAsFixed(2),
                      ),
                      style: TextStyle(
                        decoration: TextDecoration.lineThrough,
                        color: Colors.grey.shade700,
                        fontSize: 17,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  _SavingsBadge(
                    text: _localizedSavingsLabel(context, deal),
                    color: deal.accentColor,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _localizedExpiryLabel(context, deal),
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 17),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DealCard extends StatelessWidget {
  final LocalDeal deal;
  final bool isSaved;
  final VoidCallback onToggleSave;

  const _DealCard({
    required this.deal,
    required this.isSaved,
    required this.onToggleSave,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: const Color(0xFFFFFFFF),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  deal.imagePath,
                  width: 110,
                  height: 110,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      width: 110,
                      height: 110,
                      color: deal.accentColor.withValues(alpha: 0.12),
                      child: Icon(
                        Icons.local_offer_outlined,
                        color: deal.accentColor,
                        size: 32,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          _storeLogoPath(deal.store),
                          height: 48,
                          width: 84,
                          fit: BoxFit.contain,
                          alignment: Alignment.centerLeft,
                          errorBuilder: (context, error, stackTrace) {
                            return SizedBox(
                              width: 84,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Icon(
                                  Icons.storefront,
                                  size: 40,
                                  color: deal.accentColor,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            deal.store,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: deal.accentColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: onToggleSave,
                          tooltip: isSaved
                              ? AppLocalizations.of(context)!.removeFromSaved
                              : AppLocalizations.of(context)!.saveDeal,
                          icon: Icon(
                            isSaved ? Icons.star : Icons.star_border,
                            color: isSaved
                                ? Colors.amber.shade700
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      deal.item,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                        color: Color(0xFF172033),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _PriceAndUnits(deal: deal),
                    if (deal.regularPrice != null &&
                        deal.regularPrice! > 0) ...[
                      const SizedBox(height: 3),
                      Text(
                        AppLocalizations.of(context)!.regularPriceValue(
                          deal.regularPrice!.toStringAsFixed(2),
                        ),
                        style: TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: Colors.grey.shade700,
                          fontSize: 17,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    _SavingsBadge(
                      text: _localizedSavingsLabel(context, deal),
                      color: deal.accentColor,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _localizedExpiryLabel(context, deal),
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Price and unit on one line when they fit; the unit wraps to a second
// line when the card is narrow. This replaces the overflowing Row.
class _PriceAndUnits extends StatelessWidget {
  final LocalDeal deal;

  const _PriceAndUnits({required this.deal});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 2,
      children: [
        Text(
          deal.priceLabel,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: Color(0xFF172033),
          ),
        ),
        if (deal.units.isNotEmpty)
          Text(
            deal.units,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

class _SavingsBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _SavingsBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyDealsCard extends StatelessWidget {
  final String message;

  const _EmptyDealsCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.search_off_outlined,
              size: 38,
              color: Color(0xFF0C7A6C),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19),
            ),
          ],
        ),
      ),
    );
  }
}
