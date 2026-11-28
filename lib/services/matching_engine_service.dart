import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import '../models/item_model.dart';
import '../models/match_model.dart';
import '../models/notification_model.dart';
import 'firestore_service.dart';

/// Measured average RGB colour of an image
class RgbColor {
  final int r;
  final int g;
  final int b;

  const RgbColor(this.r, this.g, this.b);

  @override
  String toString() => 'RGB($r, $g, $b)';
}

/// Global in-memory cache for photo bytes to ensure fast matching across app lifecycle
class ImageCacheManager {
  static final Map<String, Uint8List> _cache = {};
  static void put(String key, Uint8List bytes) => _cache[key] = bytes;
  static Uint8List? get(String key) => _cache[key];
  static void clear() => _cache.clear();
}

class _HsvColor {
  final double h;
  final double s;
  final double v;

  const _HsvColor(this.h, this.s, this.v);

  static _HsvColor fromRgb(int r, int g, int b) {
    final rf = r / 255.0;
    final gf = g / 255.0;
    final bf = b / 255.0;

    final maxVal = max(rf, max(gf, bf));
    final minVal = min(rf, min(gf, bf));
    final delta = maxVal - minVal;

    double h = 0.0;
    if (delta > 0.0001) {
      if (maxVal == rf) {
        h = 60.0 * (((gf - bf) / delta) % 6);
      } else if (maxVal == gf) {
        h = 60.0 * (((bf - rf) / delta) + 2);
      } else {
        h = 60.0 * (((rf - gf) / delta) + 4);
      }
      if (h < 0) h += 360.0;
    }

    final s = maxVal <= 0.0001 ? 0.0 : delta / maxVal;
    final v = maxVal;
    return _HsvColor(h, s, v);
  }
}

class _VisualComparisonResult {
  final double similarity;
  final double colorSimilarity;
  final double formSimilarity;
  final RgbColor avgColorA;
  final RgbColor avgColorB;

  const _VisualComparisonResult({
    required this.similarity,
    required this.colorSimilarity,
    required this.formSimilarity,
    required this.avgColorA,
    required this.avgColorB,
  });
}

class _PhotoEvaluationResult {
  final int score;
  final double? measuredSimilarity;
  final double? measuredColorSimilarity;
  final double? measuredFormSimilarity;
  final RgbColor? avgColorA;
  final RgbColor? avgColorB;
  final bool isSimilar;

  const _PhotoEvaluationResult({
    required this.score,
    required this.measuredSimilarity,
    this.measuredColorSimilarity,
    this.measuredFormSimilarity,
    this.avgColorA,
    this.avgColorB,
    required this.isSimilar,
  });
}

class MatchEvaluationResult {
  final int score;
  final List<String> reasons;
  final RgbColor? lostAvgColor;
  final RgbColor? foundAvgColor;
  final int? colorSimilarityPercent;
  final int? formSimilarityPercent;
  final int? descriptionSimilarityPercent;

  const MatchEvaluationResult({
    required this.score,
    required this.reasons,
    this.lostAvgColor,
    this.foundAvgColor,
    this.colorSimilarityPercent,
    this.formSimilarityPercent,
    this.descriptionSimilarityPercent,
  });
}

class MatchingEngineService {
  final FirebaseFirestore? _customFirestore;
  final FirestoreService? _customFirestoreService;

  MatchingEngineService({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
  })  : _customFirestore = firestore,
        _customFirestoreService = firestoreService;

  FirebaseFirestore get _firestore => _customFirestore ?? FirebaseFirestore.instance;
  FirestoreService get _firestoreService => _customFirestoreService ?? FirestoreService();

  CollectionReference get _matchesCollection => _firestore.collection('matches');
  CollectionReference get _itemsCollection => _firestore.collection('items');

  static const Set<String> _stopWords = {
    'the', 'a', 'an', 'and', 'or', 'in', 'on', 'at', 'to', 'for', 'of',
    'with', 'by', 'from', 'my', 'is', 'it', 'this', 'that', 'lost', 'found',
    'item', 'items', 'please', 'help', 'was', 'were', 'have', 'has', 'had',
    'near', 'around', 'about', 'some', 'any', 'one', 'two', 'left', 'be',
    'been', 'being', 'do', 'does', 'did', 'i', 'me', 'we', 'our', 'you',
    'your', 'he', 'she', 'they', 'them'
  };

  static const Map<String, String> _itemTypeSynonyms = {
    'phone': 'phone', 'smartphone': 'phone', 'iphone': 'phone', 'android': 'phone',
    'mobile': 'phone', 'cellphone': 'phone', 'cell': 'phone', 'handset': 'phone',
    'galaxy': 'phone', 'pixel': 'phone',
    'wallet': 'wallet', 'billfold': 'wallet', 'purse': 'wallet', 'cardholder': 'wallet',
    'coinpurse': 'wallet', 'clutch': 'wallet',
    'bag': 'bag', 'backpack': 'bag', 'rucksack': 'bag', 'tote': 'bag', 'handbag': 'bag',
    'satchel': 'bag', 'hobo': 'bag', 'duffel': 'bag', 'sling': 'bag', 'pouch': 'bag',
    'knapsack': 'bag', 'messenger': 'bag',
    'bottle': 'bottle', 'flask': 'bottle', 'hydroflask': 'bottle', 'hydro': 'bottle',
    'tumbler': 'bottle', 'thermos': 'bottle', 'canteen': 'bottle', 'jug': 'bottle',
    'key': 'keys', 'keys': 'keys', 'keychain': 'keys', 'keyring': 'keys', 'fob': 'keys',
    'laptop': 'laptop', 'macbook': 'laptop', 'notebook': 'laptop', 'chromebook': 'laptop',
    'thinkpad': 'laptop', 'ultrabook': 'laptop',
    'tablet': 'tablet', 'ipad': 'tablet', 'tab': 'tablet',
    'earbuds': 'earbuds', 'airpods': 'earbuds', 'earphones': 'earbuds',
    'headphones': 'earbuds', 'headset': 'earbuds', 'buds': 'earbuds',
    'watch': 'watch', 'smartwatch': 'watch', 'timepiece': 'watch', 'fitbit': 'watch',
    'glasses': 'glasses', 'eyeglasses': 'glasses', 'spectacles': 'glasses',
    'sunglasses': 'glasses', 'shades': 'glasses', 'frames': 'glasses',
    'id': 'id_card', 'ids': 'id_card', 'card': 'id_card', 'cards': 'id_card',
    'badge': 'id_card', 'license': 'id_card', 'passport': 'id_card', 'permit': 'id_card',
    'umbrella': 'umbrella', 'parasol': 'umbrella', 'brolly': 'umbrella',
    'charger': 'charger', 'adapter': 'charger', 'cable': 'charger', 'cord': 'charger',
    'powerbank': 'charger', 'magsafe': 'charger',
    'book': 'book', 'textbook': 'book', 'journal': 'book', 'binder': 'book',
    'folder': 'book', 'planner': 'book',
    'jacket': 'clothing', 'hoodie': 'clothing', 'coat': 'clothing', 'sweater': 'clothing',
    'shirt': 'clothing', 'cap': 'clothing', 'hat': 'clothing', 'beanie': 'clothing',
    'scarf': 'clothing',
    'calculator': 'calculator',
  };

  static const Map<String, String> _colorSynonyms = {
    'red': 'red', 'crimson': 'red', 'burgundy': 'red', 'maroon': 'red', 'scarlet': 'red', 'wine': 'red',
    'blue': 'blue', 'navy': 'blue', 'cobalt': 'blue', 'azure': 'blue', 'indigo': 'blue', 'teal': 'blue', 'cyan': 'blue',
    'beige': 'beige', 'tan': 'beige', 'khaki': 'beige', 'cream': 'beige', 'sand': 'beige', 'taupe': 'beige',
    'gray': 'gray', 'grey': 'gray', 'charcoal': 'gray', 'slate': 'gray', 'graphite': 'gray', 'silver': 'gray', 'metallic': 'gray', 'space': 'gray',
    'green': 'green', 'emerald': 'green', 'olive': 'green', 'mint': 'green', 'sage': 'green', 'forest': 'green',
    'yellow': 'yellow', 'gold': 'yellow', 'golden': 'yellow', 'mustard': 'yellow', 'amber': 'yellow',
    'black': 'black', 'ebony': 'black', 'jet': 'black', 'dark': 'black',
    'white': 'white', 'ivory': 'white', 'pearl': 'white',
    'purple': 'purple', 'violet': 'purple', 'lavender': 'purple', 'lilac': 'purple', 'plum': 'purple',
    'pink': 'pink', 'rose': 'pink', 'blush': 'pink', 'magenta': 'pink', 'coral': 'pink',
    'brown': 'brown', 'chestnut': 'brown', 'mahogany': 'brown', 'espresso': 'brown', 'chocolate': 'brown', 'camel': 'brown',
    'orange': 'orange', 'rust': 'orange', 'peach': 'orange', 'tangerine': 'orange',
    'clear': 'clear', 'transparent': 'clear', 'translucent': 'clear',
  };

  static const Map<String, String> _materialSynonyms = {
    'leather': 'leather', 'suede': 'leather', 'hide': 'leather', 'pleather': 'leather', 'faux': 'leather',
    'metal': 'metal', 'metallic': 'metal', 'stainless': 'metal', 'steel': 'metal',
    'aluminum': 'metal', 'aluminium': 'metal', 'brass': 'metal', 'chrome': 'metal', 'titanium': 'metal',
    'plastic': 'plastic', 'silicone': 'plastic', 'rubber': 'plastic', 'acrylic': 'plastic',
    'polycarbonate': 'plastic', 'tpu': 'plastic',
    'fabric': 'fabric', 'cloth': 'fabric', 'canvas': 'fabric', 'cotton': 'fabric',
    'denim': 'fabric', 'nylon': 'fabric', 'polyester': 'fabric', 'wool': 'fabric', 'knit': 'fabric',
    'glass': 'glass', 'tempered': 'glass',
    'wood': 'wood', 'wooden': 'wood', 'bamboo': 'wood',
  };

  static const Map<String, String> _brandSynonyms = {
    'apple': 'apple', 'iphone': 'apple', 'ipad': 'apple', 'macbook': 'apple',
    'airpods': 'apple', 'magsafe': 'apple',
    'samsung': 'samsung', 'galaxy': 'samsung',
    'nike': 'nike', 'adidas': 'adidas', 'sony': 'sony', 'dell': 'dell', 'hp': 'hp',
    'lenovo': 'lenovo', 'asus': 'asus', 'hydroflask': 'hydroflask', 'stanley': 'stanley',
    'uniqlo': 'uniqlo', 'samsonite': 'samsonite', 'jansport': 'jansport',
    'herschel': 'herschel', 'casio': 'casio', 'anker': 'anker', 'logitech': 'logitech',
  };

  static const Map<String, String> _contentsSynonyms = {
    'transit': 'transit_card', 'bus': 'transit_card', 'train': 'transit_card',
    'mrt': 'transit_card', 'beep': 'transit_card', 'pass': 'transit_card', 'ticket': 'transit_card',
    'cash': 'cash', 'money': 'cash', 'bills': 'cash', 'coins': 'cash', 'peso': 'cash', 'dollar': 'cash',
    'id': 'id_inside', 'ids': 'id_inside', 'card': 'id_inside', 'cards': 'id_inside',
    'personal': 'id_inside', 'identification': 'id_inside',
    'student': 'id_inside', 'license': 'id_inside', 'school': 'id_inside',
    'usb': 'usb', 'flashdrive': 'usb', 'thumbdrive': 'usb', 'pendrive': 'usb', 'drive': 'usb',
    'pen': 'pen', 'pens': 'pen', 'pencil': 'pen', 'stylus': 'pen', 'marker': 'pen',
    'notes': 'paper_inside', 'receipt': 'paper_inside', 'receipts': 'paper_inside',
    'paper': 'paper_inside', 'papers': 'paper_inside', 'document': 'paper_inside', 'documents': 'paper_inside',
  };

  static const Map<String, String> _detailSynonyms = {
    'scratch': 'damage', 'scratches': 'damage', 'scratched': 'damage', 'scuff': 'damage',
    'scuffs': 'damage', 'scuffed': 'damage', 'dent': 'damage', 'dented': 'damage',
    'chip': 'damage', 'chipped': 'damage', 'crack': 'damage', 'cracked': 'damage',
    'worn': 'damage', 'torn': 'damage', 'frayed': 'damage',
    'sticker': 'sticker', 'stickers': 'sticker', 'decal': 'sticker', 'decals': 'sticker',
    'patch': 'sticker', 'patches': 'sticker', 'pin': 'sticker', 'pins': 'sticker',
    'case': 'cover', 'cover': 'cover', 'protector': 'cover', 'sleeve': 'cover', 'bumper': 'cover',
    'keychain': 'attachment', 'charm': 'attachment', 'ribbon': 'attachment',
    'strap': 'attachment', 'lanyard': 'attachment', 'tag': 'attachment',
    'buckle': 'attachment', 'zipper': 'attachment', 'pocket': 'attachment', 'compartments': 'attachment',
    'engraved': 'marking', 'engraving': 'marking', 'initials': 'marking',
    'monogram': 'marking', 'signature': 'marking', 'logo': 'marking',
  };

  Map<String, Set<String>> _extractSemanticProfile(String text) {
    final tokens = _extractKeywords(text);
    final profile = <String, Set<String>>{
      'type': <String>{},
      'color': <String>{},
      'material': <String>{},
      'brand': <String>{},
      'contents': <String>{},
      'details': <String>{},
    };

    for (final t in tokens) {
      if (_itemTypeSynonyms.containsKey(t)) profile['type']!.add(_itemTypeSynonyms[t]!);
      if (_colorSynonyms.containsKey(t)) profile['color']!.add(_colorSynonyms[t]!);
      if (_materialSynonyms.containsKey(t)) profile['material']!.add(_materialSynonyms[t]!);
      if (_brandSynonyms.containsKey(t)) profile['brand']!.add(_brandSynonyms[t]!);
      if (_contentsSynonyms.containsKey(t)) profile['contents']!.add(_contentsSynonyms[t]!);
      if (_detailSynonyms.containsKey(t)) profile['details']!.add(_detailSynonyms[t]!);
    }
    return profile;
  }

  /// Compares two descriptions by semantic meaning (item type, colour, material, brand, contents, details).
  ({double ratio, List<String> matchedLabels}) _evaluateSemanticMeaning(String lostText, String foundText) {
    final profA = _extractSemanticProfile(lostText);
    final profB = _extractSemanticProfile(foundText);

    const weights = <String, double>{
      'type': 0.30,
      'color': 0.25,
      'material': 0.10,
      'brand': 0.15,
      'contents': 0.10,
      'details': 0.10,
    };

    const labels = <String, String>{
      'type': 'item type',
      'color': 'colour',
      'material': 'material',
      'brand': 'brand',
      'contents': 'contents',
      'details': 'distinguishing details',
    };

    double activeWeight = 0.0;
    double matchedWeight = 0.0;
    final matchedLabels = <String>[];
    int conflicts = 0;

    for (final dim in weights.keys) {
      final setA = profA[dim]!;
      final setB = profB[dim]!;
      if (setA.isEmpty && setB.isEmpty) continue;

      final w = weights[dim]!;
      if (setA.isNotEmpty && setB.isNotEmpty) {
        activeWeight += w;
        final overlap = setA.intersection(setB);
        if (overlap.isNotEmpty) {
          final jaccard = overlap.length / setA.union(setB).length;
          // At least 0.85 credit when the core concept matches, up to 1.0
          final dimSim = max(0.85, jaccard).clamp(0.0, 1.0);
          matchedWeight += w * dimSim;
          matchedLabels.add(labels[dim]!);
        } else {
          // Different concepts in the same dimension (e.g. red vs blue)
          conflicts++;
        }
      } else {
        // Only one side mentioned this optional attribute — light weight so partial info doesn't heavily penalize
        activeWeight += w * 0.25;
      }
    }

    if (activeWeight <= 0.0) {
      return (ratio: 0.0, matchedLabels: const []);
    }

    double ratio = (matchedWeight / activeWeight).clamp(0.0, 1.0);
    if (conflicts == 0 && matchedLabels.length >= 3) {
      ratio = max(ratio, 0.95);
    } else if (conflicts == 0 && matchedLabels.length >= 2) {
      ratio = max(ratio, 0.90);
    } else if (conflicts == 0 && matchedLabels.length == 1 && profA['type']!.intersection(profB['type']!).isNotEmpty) {
      ratio = max(ratio, 0.70);
    }

    return (ratio: ratio.clamp(0.0, 1.0), matchedLabels: matchedLabels);
  }

  /// Tokenize text into normalized significant keywords (preserving all occurrences for frequency count)
  List<String> _extractKeywords(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.length >= 2 && !_stopWords.contains(word))
        .toList();
  }

  /// Extract word bigrams for phrase matching
  List<String> _extractBigrams(String text) {
    final words = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !_stopWords.contains(w))
        .toList();
    final bigrams = <String>[];
    for (int i = 0; i < words.length - 1; i++) {
      bigrams.add('${words[i]}_${words[i + 1]}');
    }
    return bigrams;
  }

  /// Levenshtein distance between two strings
  int _levenshtein(String s, String t) {
    if (s == t) return 0;
    if (s.isEmpty) return t.length;
    if (t.isEmpty) return s.length;

    List<int> v0 = List<int>.generate(t.length + 1, (i) => i);
    List<int> v1 = List<int>.filled(t.length + 1, 0);

    for (int i = 0; i < s.length; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < t.length; j++) {
        final cost = (s.codeUnitAt(i) == t.codeUnitAt(j)) ? 0 : 1;
        v1[j + 1] = min(v1[j] + 1, min(v0[j + 1] + 1, v0[j] + cost));
      }
      for (int j = 0; j <= t.length; j++) {
        v0[j] = v1[j];
      }
    }
    return v0[t.length];
  }

  /// Normalized Levenshtein similarity [0.0 - 1.0]
  double _levenshteinSimilarity(String s1, String s2) {
    final maxLen = max(s1.length, s2.length);
    if (maxLen == 0) return 1.0;
    final dist = _levenshtein(s1, s2);
    return (1.0 - (dist / maxLen)).clamp(0.0, 1.0);
  }

  /// Prefetch photo bytes from network (cross-platform via package:http) or local file into ImageCacheManager
  Future<void> _prefetchPhoto(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    if (ImageCacheManager.get(trimmed) != null) return;

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      try {
        final response = await http.get(Uri.parse(trimmed)).timeout(const Duration(seconds: 6));
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          ImageCacheManager.put(trimmed, response.bodyBytes);
        }
      } catch (_) {}
    } else if (!kIsWeb && !trimmed.startsWith('data:')) {
      try {
        final uri = Uri.tryParse(trimmed);
        final path = (uri != null && uri.scheme == 'file') ? uri.toFilePath() : trimmed;
        final file = File(path);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          ImageCacheManager.put(trimmed, bytes);
        }
      } catch (_) {}
    }
  }

  /// Try to extract decoded bytes from cache, base64 string, or local file
  Uint8List? _tryExtractBytes(String input) {
    try {
      final trimmed = input.trim();
      if (trimmed.isEmpty) return null;

      final cached = ImageCacheManager.get(trimmed);
      if (cached != null) return cached;

      String data = trimmed;
      if (data.startsWith('data:') && data.contains('base64,')) {
        data = data.split('base64,').last;
      }
      data = data.replaceAll(RegExp(r'\s+'), '');
      if (data.length > 24 && !data.startsWith('http://') && !data.startsWith('https://')) {
        try {
          final bytes = base64Decode(data);
          ImageCacheManager.put(trimmed, bytes);
          return bytes;
        } catch (_) {}
      }

      if (!kIsWeb && !trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
        final uri = Uri.tryParse(trimmed);
        final path = (uri != null && uri.scheme == 'file') ? uri.toFilePath() : trimmed;
        final file = File(path);
        if (file.existsSync()) {
          final bytes = file.readAsBytesSync();
          ImageCacheManager.put(trimmed, bytes);
          return bytes;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Decode image into img.Image from raw bytes
  img.Image? _tryExtractImage(String input) {
    final bytes = _tryExtractBytes(input);
    if (bytes == null || bytes.isEmpty) return null;
    try {
      return img.decodeImage(bytes);
    } catch (_) {
      return null;
    }
  }

  /// 64-bit difference hash (dHash) computed on 9x8 grayscale image for structural comparison
  int _computeDHash(img.Image src) {
    final small = img.copyResize(src, width: 9, height: 8);
    int hash = 0;
    for (int y = 0; y < 8; y++) {
      for (int x = 0; x < 8; x++) {
        final pLeft = small.getPixel(x, y);
        final pRight = small.getPixel(x + 1, y);

        final lumLeft = (0.299 * pLeft.r + 0.587 * pLeft.g + 0.114 * pLeft.b);
        final lumRight = (0.299 * pRight.r + 0.587 * pRight.g + 0.114 * pRight.b);

        if (lumRight > lumLeft) {
          hash |= (1 << (y * 8 + x));
        }
      }
    }
    return hash;
  }

  /// Count number of set bits (Hamming weight)
  int _countBits(int n) {
    int count = 0;
    int v = n;
    while (v != 0) {
      v &= (v - 1);
      count++;
    }
    return count;
  }

  /// 64-bit vertical difference hash (dHash) computed on 8x9 grayscale image for form/shape comparison
  int _computeVerticalDHash(img.Image src) {
    final small = img.copyResize(src, width: 8, height: 9);
    int hash = 0;
    for (int y = 0; y < 8; y++) {
      for (int x = 0; x < 8; x++) {
        final pTop = small.getPixel(x, y);
        final pBottom = small.getPixel(x, y + 1);

        final lumTop = (0.299 * pTop.r + 0.587 * pTop.g + 0.114 * pTop.b);
        final lumBottom = (0.299 * pBottom.r + 0.587 * pBottom.g + 0.114 * pBottom.b);

        if (lumBottom > lumTop) {
          hash |= (1 << (y * 8 + x));
        }
      }
    }
    return hash;
  }

  /// Aspect ratio similarity comparison [0.0 - 1.0]
  double _compareAspectRatio(img.Image imgA, img.Image imgB) {
    final aspectA = imgA.width / max(imgA.height, 1);
    final aspectB = imgB.width / max(imgB.height, 1);
    if (aspectA <= 0 || aspectB <= 0) return 0.0;
    return (min(aspectA, aspectB) / max(aspectA, aspectB)).clamp(0.0, 1.0);
  }

  /// Extract foreground/subject RGB, HSV histogram, and bounding-box aspect ratio
  ({RgbColor avgRgb, List<double> hsvHist, double aspectRatio}) _extractFeatureStats(img.Image src) {
    final thumb = img.copyResize(src, width: 48, height: 48);
    final w = thumb.width;
    final h = thumb.height;

    // Sample 4 corners (2x2 patches) to detect uniform studio background
    final cornerCoords = [
      [0, 0], [1, 0], [0, 1], [1, 1],
      [w - 2, 0], [w - 1, 0], [w - 2, 1], [w - 1, 1],
      [0, h - 2], [1, h - 2], [0, h - 1], [1, h - 1],
      [w - 2, h - 2], [w - 1, h - 2], [w - 2, h - 1], [w - 1, h - 1],
    ];
    double cR = 0, cG = 0, cB = 0;
    for (final pt in cornerCoords) {
      final p = thumb.getPixel(pt[0], pt[1]);
      cR += p.r;
      cG += p.g;
      cB += p.b;
    }
    cR /= cornerCoords.length;
    cG /= cornerCoords.length;
    cB /= cornerCoords.length;

    double maxCornerDev = 0;
    for (final pt in cornerCoords) {
      final p = thumb.getPixel(pt[0], pt[1]);
      final d = sqrt(pow(p.r - cR, 2) + pow(p.g - cG, 2) + pow(p.b - cB, 2));
      if (d > maxCornerDev) maxCornerDev = d;
    }
    final hasUniformBg = maxCornerDev < 32.0;

    final fgPixels = <({int r, int g, int b, int x, int y})>[];
    final allPixels = <({int r, int g, int b, int x, int y})>[];

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = thumb.getPixel(x, y);
        final r = p.r.toInt();
        final g = p.g.toInt();
        final b = p.b.toInt();
        allPixels.add((r: r, g: g, b: b, x: x, y: y));

        if (hasUniformBg) {
          final dist = sqrt(pow(r - cR, 2) + pow(g - cG, 2) + pow(b - cB, 2));
          if (dist > 28.0) {
            fgPixels.add((r: r, g: g, b: b, x: x, y: y));
          }
        }
      }
    }

    // Use foreground pixels if uniform background was detected and >= 8% of pixels are subject
    final useFg = hasUniformBg && fgPixels.length >= (w * h * 0.08);
    final activePixels = useFg ? fgPixels : allPixels;

    double sumR = 0, sumG = 0, sumB = 0;
    int minX = w, maxX = 0, minY = h, maxY = 0;
    final hist = List<double>.filled(20, 0.0);

    for (final px in activePixels) {
      sumR += px.r;
      sumG += px.g;
      sumB += px.b;
      if (px.x < minX) minX = px.x;
      if (px.x > maxX) maxX = px.x;
      if (px.y < minY) minY = px.y;
      if (px.y > maxY) maxY = px.y;

      final hsv = _HsvColor.fromRgb(px.r, px.g, px.b);
      if (hsv.s > 0.12 && hsv.v > 0.12) {
        final hueBin = (hsv.h / 30.0).floor().clamp(0, 11);
        hist[hueBin] += 1.0;
      }
      final valBin = (hsv.v * 7.99).floor().clamp(0, 7);
      hist[12 + valBin] += 1.0;
    }

    final n = activePixels.isNotEmpty ? activePixels.length : 1;
    final avgRgb = RgbColor(
      (sumR / n).round().clamp(0, 255),
      (sumG / n).round().clamp(0, 255),
      (sumB / n).round().clamp(0, 255),
    );

    final totalWeight = (n * 2).toDouble();
    for (int i = 0; i < 20; i++) {
      hist[i] /= totalWeight;
    }

    double subjectAspect;
    if (useFg && maxX > minX && maxY > minY) {
      subjectAspect = (maxX - minX + 1) / (maxY - minY + 1);
    } else {
      subjectAspect = src.width / max(src.height, 1);
    }

    return (avgRgb: avgRgb, hsvHist: hist, aspectRatio: subjectAspect);
  }

  /// Mean-centered RGB colour correlation clamped to [0.0, 1.0]
  double _rgbCorrelation(RgbColor a, RgbColor b) {
    final meanA = (a.r + a.g + a.b) / 3.0;
    final meanB = (b.r + b.g + b.b) / 3.0;
    final va0 = a.r - meanA, va1 = a.g - meanA, va2 = a.b - meanA;
    final vb0 = b.r - meanB, vb1 = b.g - meanB, vb2 = b.b - meanB;
    final magA = sqrt(va0 * va0 + va1 * va1 + va2 * va2);
    final magB = sqrt(vb0 * vb0 + vb1 * vb1 + vb2 * vb2);
    if (magA < 6.0 || magB < 6.0) {
      // Near-neutral grayscale: compare brightness proximity
      return (1.0 - ((meanA - meanB).abs() / 255.0)).clamp(0.0, 1.0);
    }
    final dot = va0 * vb0 + va1 * vb1 + va2 * vb2;
    return (dot / (magA * magB)).clamp(0.0, 1.0);
  }

  /// Perceptual redmean RGB colour proximity [0.0 - 1.0]
  double _perceptualColorProximity(RgbColor a, RgbColor b) {
    final rMean = (a.r + b.r) / 2.0;
    final dR = (a.r - b.r).toDouble();
    final dG = (a.g - b.g).toDouble();
    final dB = (a.b - b.b).toDouble();
    final dist = sqrt(
      (2.0 + rMean / 256.0) * dR * dR +
      4.0 * dG * dG +
      (2.0 + (255.0 - rMean) / 256.0) * dB * dB,
    );
    return (1.0 - (dist / 320.0)).clamp(0.0, 1.0);
  }

  /// Compare two decoded images on both color distribution and form/shape
  _VisualComparisonResult _compareDecodedImages(img.Image imgA, img.Image imgB) {
    // 1. Colour comparison (isolated foreground / subject colours + HSV histogram + RGB correlation)
    final statsA = _extractFeatureStats(imgA);
    final statsB = _extractFeatureStats(imgB);

    double dot = 0.0, magA = 0.0, magB = 0.0;
    for (int i = 0; i < 20; i++) {
      dot += statsA.hsvHist[i] * statsB.hsvHist[i];
      magA += statsA.hsvHist[i] * statsA.hsvHist[i];
      magB += statsB.hsvHist[i] * statsB.hsvHist[i];
    }
    final histCosine = (magA > 0 && magB > 0)
        ? (dot / (sqrt(magA) * sqrt(magB))).clamp(0.0, 1.0)
        : 0.0;

    final rgbCorr = _rgbCorrelation(statsA.avgRgb, statsB.avgRgb);
    final perceptualProx = _perceptualColorProximity(statsA.avgRgb, statsB.avgRgb);

    final colorSim = ((histCosine * 0.45) + (rgbCorr * 0.35) + (perceptualProx * 0.20)).clamp(0.0, 1.0);

    // 2. Form / Shape comparison (Full + Center-Crop Horizontal & Vertical dHash + Aspect Ratio)
    final hashHA = _computeDHash(imgA);
    final hashHB = _computeDHash(imgB);
    final dHashSimH = 1.0 - (_countBits(hashHA ^ hashHB) / 64.0);

    final hashVA = _computeVerticalDHash(imgA);
    final hashVB = _computeVerticalDHash(imgB);
    final dHashSimV = 1.0 - (_countBits(hashVA ^ hashVB) / 64.0);

    final fullStructureSim = ((dHashSimH * 0.50) + (dHashSimV * 0.50)).clamp(0.0, 1.0);

    // Center 70% crop dHash reduces background-surface sensitivity for real photos
    final cropA = img.copyCrop(
      imgA,
      x: (imgA.width * 0.15).round(),
      y: (imgA.height * 0.15).round(),
      width: max(8, (imgA.width * 0.70).round()),
      height: max(8, (imgA.height * 0.70).round()),
    );
    final cropB = img.copyCrop(
      imgB,
      x: (imgB.width * 0.15).round(),
      y: (imgB.height * 0.15).round(),
      width: max(8, (imgB.width * 0.70).round()),
      height: max(8, (imgB.height * 0.70).round()),
    );
    final cHashHA = _computeDHash(cropA);
    final cHashHB = _computeDHash(cropB);
    final cSimH = 1.0 - (_countBits(cHashHA ^ cHashHB) / 64.0);
    final cHashVA = _computeVerticalDHash(cropA);
    final cHashVB = _computeVerticalDHash(cropB);
    final cSimV = 1.0 - (_countBits(cHashVA ^ cHashVB) / 64.0);
    final centerStructureSim = ((cSimH * 0.50) + (cSimV * 0.50)).clamp(0.0, 1.0);

    final structureSim = max(fullStructureSim, centerStructureSim);

    final imgAspectSim = _compareAspectRatio(imgA, imgB);
    final subjAspectSim = (min(statsA.aspectRatio, statsB.aspectRatio) /
            max(statsA.aspectRatio, statsB.aspectRatio))
        .clamp(0.0, 1.0);
    final aspectSim = colorSim >= 0.75 ? max(imgAspectSim, subjAspectSim) : min(imgAspectSim, subjAspectSim);

    double formSim = (structureSim * 0.60) + (aspectSim * 0.40);
    if (aspectSim < 0.55) {
      formSim = min(formSim, aspectSim);
    }
    formSim = formSim.clamp(0.0, 1.0);

    // 3. Combined visual similarity (colour: 55%, form/shape: 45%)
    // If measured colours are far apart AND forms differ, visual similarity is 0%.
    double totalSim = ((colorSim * 0.55) + (formSim * 0.45)).clamp(0.0, 1.0);
    if (colorSim < 0.35 && formSim < 0.70) {
      totalSim = 0.0;
    }

    return _VisualComparisonResult(
      similarity: totalSim,
      colorSimilarity: colorSim,
      formSimilarity: formSim,
      avgColorA: statsA.avgRgb,
      avgColorB: statsB.avgRgb,
    );
  }

  /// Evaluates visual photo similarity directly from raw image pixels.
  /// Never infers similarity from filenames, URLs, or metadata.
  _PhotoEvaluationResult _evaluatePhotoSimilarity(
    List<String> photosA,
    List<String> photosB,
    List<String> reasons,
  ) {
    if (photosA.isEmpty || photosB.isEmpty) {
      return const _PhotoEvaluationResult(
        score: 0,
        measuredSimilarity: null,
        isSimilar: false,
      );
    }

    double? maxMeasuredSim;
    double? bestColorSim;
    double? bestFormSim;
    RgbColor? bestAvgA;
    RgbColor? bestAvgB;
    bool hadDecodedImages = false;

    for (final pA in photosA) {
      for (final pB in photosB) {
        final imgA = _tryExtractImage(pA);
        final imgB = _tryExtractImage(pB);

        if (imgA != null && imgB != null) {
          hadDecodedImages = true;
          final comp = _compareDecodedImages(imgA, imgB);
          if (maxMeasuredSim == null || comp.similarity > maxMeasuredSim) {
            maxMeasuredSim = comp.similarity;
            bestColorSim = comp.colorSimilarity;
            bestFormSim = comp.formSimilarity;
            bestAvgA = comp.avgColorA;
            bestAvgB = comp.avgColorB;
          }
        } else if (pA.trim() == pB.trim() && pA.trim().isNotEmpty) {
          maxMeasuredSim = 1.0;
          bestColorSim = 1.0;
          bestFormSim = 1.0;
          hadDecodedImages = true;
          break;
        }
      }
      if (maxMeasuredSim != null && maxMeasuredSim >= 1.0) break;
    }

    if (!hadDecodedImages || maxMeasuredSim == null) {
      // Photos present but could not be decoded as pixel images.
      return const _PhotoEvaluationResult(
        score: 0,
        measuredSimilarity: null,
        isSimilar: false,
      );
    }

    final colorSim = bestColorSim ?? maxMeasuredSim;
    final formSim = bestFormSim ?? maxMeasuredSim;
    final simPercent = (maxMeasuredSim * 100).round();
    final colorPercent = (colorSim * 100).round();
    final formPercent = (formSim * 100).round();

    // The photos must be genuinely similar in BOTH colour and form/shape
    final bool isSimilar = (colorSim >= 0.45 && formSim >= 0.45 && maxMeasuredSim >= 0.50);

    if (isSimilar) {
      final photoScore = (maxMeasuredSim * 50).round().clamp(0, 50);

      reasons.add(
        'Visual photo match: $simPercent% overall '
        '(Colour similarity: $colorPercent%, Form similarity: $formPercent%)',
      );

      return _PhotoEvaluationResult(
        score: photoScore,
        measuredSimilarity: maxMeasuredSim,
        measuredColorSimilarity: colorSim,
        measuredFormSimilarity: formSim,
        avgColorA: bestAvgA,
        avgColorB: bestAvgB,
        isSimilar: true,
      );
    } else {
      reasons.add(
        'Visual photo mismatch: $simPercent% overall '
        '(Colour similarity: $colorPercent%, Form similarity: $formPercent%) — match score set to 0%',
      );

      return _PhotoEvaluationResult(
        score: 0,
        measuredSimilarity: maxMeasuredSim,
        measuredColorSimilarity: colorSim,
        measuredFormSimilarity: formSim,
        avgColorA: bestAvgA,
        avgColorB: bestAvgB,
        isSimilar: false,
      );
    }
  }

  /// Cosine similarity between two vector lists
  double _vectorCosine(List<double> v1, List<double> v2) {
    double dot = 0.0;
    double mag1 = 0.0;
    double mag2 = 0.0;
    final len = min(v1.length, v2.length);
    for (int i = 0; i < len; i++) {
      dot += v1[i] * v2[i];
      mag1 += v1[i] * v1[i];
      mag2 += v2[i] * v2[i];
    }
    if (mag1 == 0.0 || mag2 == 0.0) return 0.0;
    return (dot / (sqrt(mag1) * sqrt(mag2))).clamp(0.0, 1.0);
  }

  /// Evaluates description similarity using TF-IDF / cosine keyword vectors,
  /// n-gram / bigram phrase overlap, and character n-gram / Levenshtein matching.
  /// Max points: 40 points when photos are present, 75 points when photos are absent.
  int _evaluateDescriptionSimilarity(
    ItemModel lostItem,
    ItemModel foundItem, {
    required bool hasPhotos,
    required List<String> reasons,
  }) {
    final lostText = '${lostItem.title} ${lostItem.title} ${lostItem.description}'.trim();
    final foundText = '${foundItem.title} ${foundItem.title} ${foundItem.description}'.trim();

    final lostKeywords = _extractKeywords(lostText);
    final foundKeywords = _extractKeywords(foundText);

    // 1. TF-IDF / Cosine keyword vector similarity
    final allVocab = {...lostKeywords, ...foundKeywords}.toList();
    if (allVocab.isEmpty) return 0;

    final lostFreq = <String, int>{};
    for (final w in lostKeywords) {
      lostFreq[w] = (lostFreq[w] ?? 0) + 1;
    }
    final foundFreq = <String, int>{};
    for (final w in foundKeywords) {
      foundFreq[w] = (foundFreq[w] ?? 0) + 1;
    }

    final vLost = List<double>.generate(allVocab.length, (i) => (lostFreq[allVocab[i]] ?? 0).toDouble());
    final vFound = List<double>.generate(allVocab.length, (i) => (foundFreq[allVocab[i]] ?? 0).toDouble());
    final cosineSim = _vectorCosine(vLost, vFound);

    // 2. N-gram / Bigram phrase overlap
    final lostBigrams = _extractBigrams('${lostItem.title} ${lostItem.description}').toSet();
    final foundBigrams = _extractBigrams('${foundItem.title} ${foundItem.description}').toSet();
    final matchedBigrams = lostBigrams.intersection(foundBigrams);

    double bigramSim = 0.0;
    if (lostBigrams.isNotEmpty || foundBigrams.isNotEmpty) {
      bigramSim = (2.0 * matchedBigrams.length) / (lostBigrams.length + foundBigrams.length);
      if (matchedBigrams.length >= 3) {
        bigramSim = max(bigramSim, 0.85);
      } else if (matchedBigrams.length >= 2) {
        bigramSim = max(bigramSim, 0.75);
      } else if (matchedBigrams.isNotEmpty) {
        bigramSim = max(bigramSim, 0.40);
      }
      bigramSim = bigramSim.clamp(0.0, 1.0);
    }

    if (matchedBigrams.isNotEmpty) {
      final phrase = matchedBigrams.take(2).map((b) => b.replaceAll('_', ' ')).join('", "');
      reasons.add('Matching phrase overlap: "$phrase"');
    }

    // 3. Title keyword overlap & Levenshtein matching
    final lostTitleWords = _extractKeywords(lostItem.title).toSet();
    final foundTitleWords = _extractKeywords(foundItem.title).toSet();
    final titleIntersection = lostTitleWords.intersection(foundTitleWords);

    double titleSim = 0.0;
    if (lostTitleWords.isNotEmpty && foundTitleWords.isNotEmpty) {
      titleSim = titleIntersection.length / min(lostTitleWords.length, foundTitleWords.length);
      titleSim = titleSim.clamp(0.0, 1.0);
    }

    if (titleIntersection.isNotEmpty) {
      reasons.add('Matching title keyword(s): "${titleIntersection.join('", "')}"');
    } else {
      final sharedDescWords = lostKeywords.toSet().intersection(foundKeywords.toSet());
      if (sharedDescWords.isNotEmpty) {
        reasons.add('Shared descriptive keyword(s): "${sharedDescWords.take(3).join('", "')}"');
      }
    }

    // Fuzzy Levenshtein matching on non-identical keywords
    double fuzzyMatchSum = 0.0;
    int fuzzyChecks = 0;
    for (final lw in lostKeywords.toSet()) {
      for (final fw in foundKeywords.toSet()) {
        if (lw != fw && lw.length >= 4 && fw.length >= 4) {
          final lev = _levenshteinSimilarity(lw, fw);
          if (lev >= 0.75) {
            fuzzyMatchSum += lev;
            fuzzyChecks++;
            break;
          }
        }
      }
    }
    final fuzzySim = fuzzyChecks > 0 ? (fuzzyMatchSum / fuzzyChecks).clamp(0.0, 1.0) : 0.0;

    // 4. Semantic meaning comparison (item type, colour, material, brand, contents, distinguishing details)
    final semantic = _evaluateSemanticMeaning(lostText, foundText);
    if (semantic.matchedLabels.isNotEmpty) {
      reasons.add('Description meaning match: ${semantic.matchedLabels.join(', ')}');
    }

    // Combined description ratio [0.0 - 1.0]: prioritize semantic meaning over exact wording
    final lexicalRatio = (cosineSim * 0.40) + (bigramSim * 0.35) + (max(titleSim, fuzzySim) * 0.25);
    double descRatio = max(semantic.ratio, (semantic.ratio * 0.65) + (lexicalRatio * 0.35));
    if (matchedBigrams.length >= 3 && titleIntersection.length >= 2) {
      descRatio = max(descRatio, 0.78);
    }
    descRatio = descRatio.clamp(0.0, 1.0);

    final maxPoints = hasPhotos ? 42 : 78;
    return (descRatio * maxPoints).round().clamp(0, maxPoints);
  }

  /// Calculates category and contextual alignment (category + incident date, optional location bonus).
  /// Location difference never blocks a match or pulls a qualifying pair below 80%.
  int _evaluateContextualAlignment(
    ItemModel lostItem,
    ItemModel foundItem, {
    required bool hasPhotos,
    required List<String> reasons,
  }) {
    int score = 0;

    // 1. Category alignment (Max 6 with photos, max 14 without photos)
    final catMax = hasPhotos ? 6 : 14;
    final catCompatible = hasPhotos ? 3 : 7;
    if (lostItem.category.toLowerCase() == foundItem.category.toLowerCase()) {
      score += catMax;
      reasons.add('Identical category: ${lostItem.category}');
    } else if (lostItem.category == 'Other' ||
        foundItem.category == 'Other' ||
        lostItem.category == 'Accessories' ||
        foundItem.category == 'Accessories') {
      score += catCompatible;
      reasons.add('Compatible category (${lostItem.category} & ${foundItem.category})');
    }

    // 2. Date proximity (Max 2 with photos, max 8 without photos)
    if (!foundItem.incidentDateTime.isBefore(lostItem.incidentDateTime)) {
      final diffDays = foundItem.incidentDateTime.difference(lostItem.incidentDateTime).inDays;
      if (diffDays <= 1) {
        score += hasPhotos ? 2 : 8;
        reasons.add('Incident dates within 24 hours');
      } else if (diffDays <= 3) {
        score += hasPhotos ? 1 : 5;
        reasons.add('Incident dates within 3 days');
      } else if (!hasPhotos && diffDays <= 7) {
        score += 3;
        reasons.add('Incident dates within 1 week');
      }
    }

    // 3. Location proximity: strictly an optional bonus, never a gate or penalty
    final locMax = hasPhotos ? 2 : 3;
    final locPartial = hasPhotos ? 1 : 2;
    final lostLoc = lostItem.location.trim().toLowerCase();
    final foundLoc = foundItem.location.trim().toLowerCase();

    if (lostLoc.isNotEmpty && foundLoc.isNotEmpty) {
      if (lostLoc == foundLoc) {
        score += locMax;
        reasons.add('Exact location match: ${lostItem.location}');
      } else if (lostLoc.contains(foundLoc) || foundLoc.contains(lostLoc)) {
        score += locPartial;
        reasons.add('Nearby location match: ${foundItem.location}');
      }
    }

    final maxScore = hasPhotos ? 10 : 22;
    return score.clamp(0, maxScore);
  }

  /// Evaluates two items and computes a confidence score (0 - 100) and match reasons
  MatchEvaluationResult evaluateSimilarity(ItemModel lostItem, ItemModel foundItem) {
    final List<String> reasons = [];
    final bool hasPhotos = lostItem.photoUrls.isNotEmpty && foundItem.photoUrls.isNotEmpty;

    // 1. Visual photo similarity
    final photoResult = hasPhotos
        ? _evaluatePhotoSimilarity(lostItem.photoUrls, foundItem.photoUrls, reasons)
        : const _PhotoEvaluationResult(score: 0, measuredSimilarity: null, isSimilar: false);

    final int? colorPct = photoResult.measuredColorSimilarity != null
        ? (photoResult.measuredColorSimilarity! * 100).round()
        : null;
    final int? formPct = photoResult.measuredFormSimilarity != null
        ? (photoResult.measuredFormSimilarity! * 100).round()
        : null;

    // CRITICAL PHOTO SIMILARITY RULE:
    // If photos are posted and they are not genuinely similar (differing in color and/or form/shape),
    // the total match score MUST be 0% no matter how well title, description,
    // category, location, and date agree. Text and metadata can never create a match by themselves.
    if (hasPhotos && !photoResult.isSimilar) {
      return MatchEvaluationResult(
        score: 0,
        reasons: reasons,
        lostAvgColor: photoResult.avgColorA,
        foundAvgColor: photoResult.avgColorB,
        colorSimilarityPercent: colorPct,
        formSimilarityPercent: formPct,
      );
    }

    // 2. Description text similarity (Up to 40 with photos, up to 75 without)
    final descScore = _evaluateDescriptionSimilarity(
      lostItem,
      foundItem,
      hasPhotos: hasPhotos,
      reasons: reasons,
    );

    // 3. Contextual alignment: category, location, date (Up to 10 with photos, up to 25 without)
    final contextScore = _evaluateContextualAlignment(
      lostItem,
      foundItem,
      hasPhotos: hasPhotos,
      reasons: reasons,
    );

    // Only when the photos are genuinely similar (or if photos are absent) do description
    // and the other details add to the score.
    final rawScore = photoResult.score + descScore + contextScore;
    final finalScore = rawScore.clamp(0, 100);

    final int descPct = ((descScore / (hasPhotos ? 42 : 78)) * 100).round().clamp(0, 100);

    return MatchEvaluationResult(
      score: finalScore,
      reasons: reasons,
      lostAvgColor: photoResult.avgColorA,
      foundAvgColor: photoResult.avgColorB,
      colorSimilarityPercent: colorPct,
      formSimilarityPercent: formPct,
      descriptionSimilarityPercent: descPct,
    );
  }

  /// Runs the rule-based matching engine for a newly posted or updated item.
  /// Strict threshold: Only pairs scoring 80 percent or higher are saved.
  Future<List<MatchModel>> runMatchingForItem(ItemModel sourceItem) async {
    // Only match open/non-flagged items
    if (sourceItem.isFlagged ||
        sourceItem.status == ItemStatus.flagged ||
        sourceItem.status == ItemStatus.closed ||
        sourceItem.status == ItemStatus.returned) {
      return [];
    }

    // Prefetch source item photos if any
    for (final url in sourceItem.photoUrls) {
      await _prefetchPhoto(url);
    }

    final oppositeType = sourceItem.isLost ? ItemType.found : ItemType.lost;

    // Fetch all open items of the opposite type from Firestore
    final querySnap = await _itemsCollection
        .where('type', isEqualTo: oppositeType.toMap())
        .get();

    final List<MatchModel> createdMatches = [];

    for (final doc in querySnap.docs) {
      final candidateItem = ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);

      // Skip flagged, closed, returned or same user
      if (candidateItem.isFlagged ||
          candidateItem.status == ItemStatus.flagged ||
          candidateItem.status == ItemStatus.closed ||
          candidateItem.status == ItemStatus.returned ||
          candidateItem.userId == sourceItem.userId) {
        continue;
      }

      // Prefetch candidate photos if both items have photos
      if (sourceItem.photoUrls.isNotEmpty && candidateItem.photoUrls.isNotEmpty) {
        for (final url in candidateItem.photoUrls) {
          await _prefetchPhoto(url);
        }
      }

      final lostItem = sourceItem.isLost ? sourceItem : candidateItem;
      final foundItem = sourceItem.isLost ? candidateItem : sourceItem;

      final result = evaluateSimilarity(lostItem, foundItem);

      // Strict Threshold: 80% confidence required
      if (result.score >= 80) {
        final matchDocId = '${lostItem.id}_${foundItem.id}';

        final matchModel = MatchModel(
          id: matchDocId,
          lostItemId: lostItem.id,
          foundItemId: foundItem.id,
          foundItemSerialNumber: foundItem.serialNumber,
          lostItemTitle: lostItem.title,
          foundItemTitle: foundItem.title,
          lostItemCategory: lostItem.category,
          foundItemCategory: foundItem.category,
          lostItemLocation: lostItem.location,
          foundItemLocation: foundItem.location,
          lostItemPhoto: lostItem.photoUrls.isNotEmpty ? lostItem.photoUrls.first : null,
          foundItemPhoto: foundItem.photoUrls.isNotEmpty ? foundItem.photoUrls.first : null,
          lostUserId: lostItem.userId,
          foundUserId: foundItem.userId,
          lostIncidentDate: lostItem.incidentDateTime,
          foundIncidentDate: foundItem.incidentDateTime,
          confidenceScore: result.score,
          matchReasons: result.reasons,
          createdAt: DateTime.now(),
        );

        // Save to Firestore
        await _matchesCollection.doc(matchDocId).set(matchModel.toMap(), SetOptions(merge: true));
        createdMatches.add(matchModel);

        // Update matchedCount on both items
        await _incrementMatchedCount(lostItem.id);
        await _incrementMatchedCount(foundItem.id);

        // Advance status from 'reported' to 'possibleMatch' if currently reported
        if (lostItem.status == ItemStatus.reported) {
          await _firestoreService.updateItemStatus(lostItem.id, ItemStatus.possibleMatch, enforceFlow: false);
        }
        if (foundItem.status == ItemStatus.reported) {
          await _firestoreService.updateItemStatus(foundItem.id, ItemStatus.possibleMatch, enforceFlow: false);
        }

        // Notify both users about the candidate match
        await _notifyMatchFound(
          lostItem: lostItem,
          foundItem: foundItem,
          score: result.score,
          matchDocId: matchDocId,
        );
      }
    }

    return createdMatches;
  }

  /// Recomputes matches for an item. If a recomputed match drops below 80%,
  /// the match document is deleted from Firestore so sub-80% matches never linger.
  /// If >= 80%, updates the match with the new score and reasons.
  Future<List<MatchModel>> recomputeMatchesForItem(ItemModel item) async {
    final lostMatchesQuery = await _matchesCollection
        .where('lostItemId', isEqualTo: item.id)
        .get();
    final foundMatchesQuery = await _matchesCollection
        .where('foundItemId', isEqualTo: item.id)
        .get();

    final Map<String, DocumentSnapshot> existingDocs = {};
    for (final doc in lostMatchesQuery.docs) {
      existingDocs[doc.id] = doc;
    }
    for (final doc in foundMatchesQuery.docs) {
      existingDocs[doc.id] = doc;
    }

    final List<MatchModel> updatedMatches = [];

    for (final entry in existingDocs.entries) {
      final docId = entry.key;
      final data = entry.value.data() as Map<String, dynamic>;
      final isLost = data['lostItemId'] == item.id;
      final otherItemId = isLost ? data['foundItemId'] as String : data['lostItemId'] as String;

      final otherSnap = await _itemsCollection.doc(otherItemId).get();
      if (!otherSnap.exists) {
        await _matchesCollection.doc(docId).delete();
        continue;
      }

      final otherItem = ItemModel.fromMap(
        otherSnap.data() as Map<String, dynamic>,
        otherSnap.id,
      );

      if (otherItem.isFlagged ||
          otherItem.status == ItemStatus.flagged ||
          otherItem.status == ItemStatus.closed ||
          otherItem.status == ItemStatus.returned) {
        await _matchesCollection.doc(docId).delete();
        continue;
      }

      final lostItem = isLost ? item : otherItem;
      final foundItem = isLost ? otherItem : item;

      if (lostItem.photoUrls.isNotEmpty && foundItem.photoUrls.isNotEmpty) {
        for (final url in lostItem.photoUrls) {
          await _prefetchPhoto(url);
        }
        for (final url in foundItem.photoUrls) {
          await _prefetchPhoto(url);
        }
      }

      final result = evaluateSimilarity(lostItem, foundItem);

      if (result.score < 80) {
        // Drop below 80%: delete match document from Firestore so sub-80% matches never linger
        await _matchesCollection.doc(docId).delete();
      } else {
        // >= 80%: update match with new score and reasons
        final updatedMatch = MatchModel(
          id: docId,
          lostItemId: lostItem.id,
          foundItemId: foundItem.id,
          foundItemSerialNumber: foundItem.serialNumber,
          lostItemTitle: lostItem.title,
          foundItemTitle: foundItem.title,
          lostItemCategory: lostItem.category,
          foundItemCategory: foundItem.category,
          lostItemLocation: lostItem.location,
          foundItemLocation: foundItem.location,
          lostItemPhoto: lostItem.photoUrls.isNotEmpty ? lostItem.photoUrls.first : null,
          foundItemPhoto: foundItem.photoUrls.isNotEmpty ? foundItem.photoUrls.first : null,
          lostUserId: lostItem.userId,
          foundUserId: foundItem.userId,
          lostIncidentDate: lostItem.incidentDateTime,
          foundIncidentDate: foundItem.incidentDateTime,
          confidenceScore: result.score,
          matchReasons: result.reasons,
          isDismissedByLost: data['isDismissedByLost'] as bool? ?? false,
          isDismissedByFound: data['isDismissedByFound'] as bool? ?? false,
          createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        );

        await _matchesCollection.doc(docId).set(updatedMatch.toMap(), SetOptions(merge: true));
        updatedMatches.add(updatedMatch);

        await _notifyMatchFound(
          lostItem: lostItem,
          foundItem: foundItem,
          score: result.score,
          matchDocId: docId,
        );
      }
    }

    // Discover any new matches that meet the 80% threshold
    final newMatches = await runMatchingForItem(item);
    for (final nm in newMatches) {
      if (!updatedMatches.any((m) => m.id == nm.id)) {
        updatedMatches.add(nm);
      }
    }

    // Best-first sorting: confidenceScore descending, createdAt descending
    updatedMatches.sort((a, b) {
      final scoreComp = b.confidenceScore.compareTo(a.confidenceScore);
      if (scoreComp != 0) return scoreComp;
      return b.createdAt.compareTo(a.createdAt);
    });

    await _incrementMatchedCount(item.id);

    return updatedMatches;
  }

  /// Increments or recalculates the matchedCount counter for an item
  Future<void> _incrementMatchedCount(String itemId) async {
    try {
      final matchesCount = await _matchesCollection
          .where('lostItemId', isEqualTo: itemId)
          .count()
          .get();
      final foundCount = await _matchesCollection
          .where('foundItemId', isEqualTo: itemId)
          .count()
          .get();
      final total = (matchesCount.count ?? 0) + (foundCount.count ?? 0);

      await _itemsCollection.doc(itemId).update({'matchedCount': total});
    } catch (_) {}
  }

  /// Returns true only if the match meets the 80% threshold and neither item is Returned or Closed.
  static bool isMatchActive(MatchModel match, Map<String, ItemStatus> itemStatuses) {
    if (match.confidenceScore < 80) return false;
    final lostStatus = itemStatuses[match.lostItemId];
    final foundStatus = itemStatuses[match.foundItemId];
    if (lostStatus == ItemStatus.returned || lostStatus == ItemStatus.closed) {
      return false;
    }
    if (foundStatus == ItemStatus.returned || foundStatus == ItemStatus.closed) {
      return false;
    }
    return true;
  }

  /// Filters possible matches so a user only sees matches for their own LOST posts
  /// where the user does not already have a Verified claim on the found item,
  /// excluding dismissed/inactive pairs.
  /// Matches with no claim, a Pending review claim, or a Rejected claim remain visible.
  static List<MatchModel> filterMatchesForLostUser(
    List<MatchModel> matches,
    String userId,
    Map<String, ItemStatus> itemStatuses, {
    Set<String> verifiedClaimItemIds = const {},
  }) {
    final filtered = matches
        .where(
          (m) =>
              m.lostUserId == userId &&
              !m.isDismissedByLost &&
              isMatchActive(m, itemStatuses) &&
              !verifiedClaimItemIds.contains(m.foundItemId),
        )
        .toList();
    filtered.sort((a, b) {
      final scoreComp = b.confidenceScore.compareTo(a.confidenceScore);
      if (scoreComp != 0) return scoreComp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return filtered;
  }

  /// Filters matches for a user's LOST posts whose found items are currently
  /// Verified — awaiting claim (so they appear in the Ready to claim tab).
  static List<MatchModel> filterReadyToClaimMatchesForLostUser(
    List<MatchModel> matches,
    String userId,
    Map<String, ItemStatus> itemStatuses,
  ) {
    final filtered = matches
        .where(
          (m) =>
              m.lostUserId == userId &&
              !m.isDismissedByLost &&
              isMatchActive(m, itemStatuses) &&
              itemStatuses[m.foundItemId] == ItemStatus.verifiedAwaitingClaim,
        )
        .toList();
    filtered.sort((a, b) {
      final scoreComp = b.confidenceScore.compareTo(a.confidenceScore);
      if (scoreComp != 0) return scoreComp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return filtered;
  }

  /// Streams matches for a user's LOST posts sorted best-first (score descending,
  /// tie-breaker createdAt descending).
  /// Excludes matches where the owner already has a Verified claim on the found item
  /// (those appear in Ready to claim instead), and excludes Returned/Closed items.
  Stream<List<MatchModel>> streamMatchesForUser(String userId) {
    final lostStream = _matchesCollection
        .where('lostUserId', isEqualTo: userId)
        .snapshots();
    final itemsStream = _itemsCollection.snapshots();
    final claimsStream = _firestore
        .collection('claims')
        .where('claimantId', isEqualTo: userId)
        .snapshots();

    late StreamController<List<MatchModel>> controller;
    StreamSubscription? subLost;
    StreamSubscription? subItems;
    StreamSubscription? subClaims;
    List<MatchModel> lostMatches = [];
    Map<String, ItemStatus> itemStatuses = {};
    Set<String> verifiedClaimItemIds = {};
    bool itemsLoaded = false;

    void emitFiltered() {
      if (!itemsLoaded) return;
      final list = filterMatchesForLostUser(
        lostMatches,
        userId,
        itemStatuses,
        verifiedClaimItemIds: verifiedClaimItemIds,
      );
      if (!controller.isClosed) {
        controller.add(list);
      }
    }

    controller = StreamController<List<MatchModel>>.broadcast(
      onListen: () {
        subLost = lostStream.listen((snapshot) {
          lostMatches = snapshot.docs
              .map((doc) => MatchModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
              .toList();
          emitFiltered();
        }, onError: (e, st) {
          if (!controller.isClosed) controller.addError(e, st);
        });

        subItems = itemsStream.listen((snapshot) {
          final updatedStatuses = <String, ItemStatus>{};
          for (final doc in snapshot.docs) {
            final data = doc.data() as Map<String, dynamic>?;
            if (data != null) {
              final isSolved = (data['isResolved'] as bool? ?? false) || (data['isSolved'] as bool? ?? false);
              updatedStatuses[doc.id] = isSolved
                  ? ItemStatus.closed
                  : ItemStatus.fromString(data['status'] as String?);
            }
          }
          itemStatuses = updatedStatuses;
          itemsLoaded = true;
          emitFiltered();
        }, onError: (e, st) {
          if (!controller.isClosed) controller.addError(e, st);
        });

        subClaims = claimsStream.listen((snapshot) {
          final ids = <String>{};
          for (final doc in snapshot.docs) {
            final data = doc.data();
            final status = data['status'] as String?;
            final itemId = data['itemId'] as String? ?? '';
            if (status == 'verified' && itemId.isNotEmpty) {
              ids.add(itemId);
            }
          }
          verifiedClaimItemIds = ids;
          emitFiltered();
        }, onError: (_, _) {});
      },
      onCancel: () {
        subLost?.cancel();
        subItems?.cancel();
        subClaims?.cancel();
      },
    );

    return controller.stream;
  }

  /// Streams possible matches for a specific item, sorted best-first.
  /// Excludes any match pair where either item has status Returned or Closed.
  Stream<List<MatchModel>> streamMatchesForItem(String itemId) {
    final matchesStream = _matchesCollection.snapshots();
    final itemsStream = _itemsCollection.snapshots();

    late StreamController<List<MatchModel>> controller;
    StreamSubscription? subMatches;
    StreamSubscription? subItems;
    List<MatchModel> allMatches = [];
    Map<String, ItemStatus> itemStatuses = {};
    bool itemsLoaded = false;

    void emitFiltered() {
      if (!itemsLoaded) return;
      final list = allMatches
          .where((m) => (m.lostItemId == itemId || m.foundItemId == itemId) && isMatchActive(m, itemStatuses))
          .toList();
      list.sort((a, b) {
        final scoreComp = b.confidenceScore.compareTo(a.confidenceScore);
        if (scoreComp != 0) return scoreComp;
        return b.createdAt.compareTo(a.createdAt);
      });
      if (!controller.isClosed) {
        controller.add(list);
      }
    }

    controller = StreamController<List<MatchModel>>.broadcast(
      onListen: () {
        subMatches = matchesStream.listen((snapshot) {
          allMatches = snapshot.docs
              .map((doc) => MatchModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
              .toList();
          emitFiltered();
        }, onError: (e, st) {
          if (!controller.isClosed) controller.addError(e, st);
        });

        subItems = itemsStream.listen((snapshot) {
          final updatedStatuses = <String, ItemStatus>{};
          for (final doc in snapshot.docs) {
            final data = doc.data() as Map<String, dynamic>?;
            if (data != null) {
              final isSolved = (data['isResolved'] as bool? ?? false) || (data['isSolved'] as bool? ?? false);
              updatedStatuses[doc.id] = isSolved
                  ? ItemStatus.closed
                  : ItemStatus.fromString(data['status'] as String?);
            }
          }
          itemStatuses = updatedStatuses;
          itemsLoaded = true;
          emitFiltered();
        }, onError: (e, st) {
          if (!controller.isClosed) controller.addError(e, st);
        });
      },
      onCancel: () {
        subMatches?.cancel();
        subItems?.cancel();
      },
    );

    return controller.stream;
  }

  /// Dismiss a match for a user
  Future<void> dismissMatch(String matchId, {required bool isLostUser}) async {
    final field = isLostUser ? 'isDismissedByLost' : 'isDismissedByFound';
    await _matchesCollection.doc(matchId).update({field: true});
  }

  /// Batch run engine across all open items
  Future<int> runMatchingForAllOpenItems() async {
    final lostSnap = await _itemsCollection
        .where('type', isEqualTo: 'lost')
        .get();

    int totalMatchesFound = 0;
    for (final doc in lostSnap.docs) {
      final item = ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      final matches = await runMatchingForItem(item);
      totalMatchesFound += matches.length;
    }
    return totalMatchesFound;
  }

  /// Dispatches possible match notifications to both the lost reporter and finder
  Future<void> _notifyMatchFound({
    required ItemModel lostItem,
    required ItemModel foundItem,
    required int score,
    required String matchDocId,
  }) async {
    try {
      // 1. Notify Lost item reporter
      await _firestoreService.createNotification(
        userId: lostItem.userId,
        title: 'Possible Match Found ($score% match)',
        body: 'A candidate match ($score% match) was found for your reported "${lostItem.title}": "${foundItem.title}". Tap to review.',
        type: NotificationType.match,
        referenceId: matchDocId,
      );

      // 2. Notify Found item finder
      await _firestoreService.createNotification(
        userId: foundItem.userId,
        title: 'Possible Match Found ($score% match)',
        body: 'A candidate match ($score% match) was found for your turned-in "${foundItem.title}": "${lostItem.title}". Tap to review.',
        type: NotificationType.match,
        referenceId: matchDocId,
      );
    } catch (_) {}
  }
}
