/// Library OPAC book search result item.
class LibraryBook {
  const LibraryBook({
    required this.detailParam,
    this.mainKey = '',
    required this.title,
    this.author = '',
    this.callNumber = '',
    this.isbn = '',
    this.publisher = '',
    this.publishYear = '',
    this.rawInfo = '',
  });

  final String detailParam;
  final String mainKey;
  final String title;
  final String author;
  final String callNumber;
  final String isbn;
  final String publisher;
  final String publishYear;
  final String rawInfo;

  factory LibraryBook.fromHtmlMap({
    required String detailParam,
    String mainKey = '',
    required String title,
    String author = '',
    String publisher = '',
    String callNumber = '',
    String isbn = '',
    String publishYear = '',
    String rawInfo = '',
  }) {
    return LibraryBook(
      detailParam: detailParam,
      mainKey: mainKey,
      title: title,
      author: author,
      callNumber: callNumber,
      isbn: isbn,
      publisher: publisher,
      publishYear: publishYear,
      rawInfo: rawInfo,
    );
  }
}

/// Library book physical holding copy status.
class LibraryBookHolding {
  const LibraryBookHolding({
    this.barcode = '',
    this.volume = '',
    this.accessionNo = '',
    this.copyType = '',
    this.status = '',
    this.price = '',
    this.holdingUnit = '',
    this.location = '',
    this.notes = '',
  });

  final String barcode;
  final String volume;
  final String accessionNo;
  final String copyType;
  final String status;
  final String price;
  final String holdingUnit;
  final String location;
  final String notes;

  bool get isAvailable => status.contains('在库') || status.contains('可借');
}

/// Library book detailed metadata and holdings.
class LibraryBookDetail {
  const LibraryBookDetail({
    required this.title,
    this.author = '',
    this.callNumber = '',
    this.subject = '',
    this.isbn = '',
    this.price = '',
    this.publishInfo = '',
    this.physicalDesc = '',
    this.series = '',
    this.summary = '',
    this.additionalInfo = const [],
    this.holdings = const [],
    this.catalogItems = const [],
  });

  final String title;
  final String author;
  final String callNumber;
  final String subject;
  final String isbn;
  final String price;
  final String publishInfo;
  final String physicalDesc;
  final String series;
  final String summary;
  final List<String> additionalInfo;
  final List<LibraryBookHolding> holdings;
  final List<MapEntry<String, String>> catalogItems;

  List<MapEntry<String, String>> get effectiveCatalogItems {
    if (catalogItems.isNotEmpty) return catalogItems;
    final items = <MapEntry<String, String>>[];
    if (author.isNotEmpty || title.isNotEmpty) {
      items.add(MapEntry(
        '题名/责任者',
        [if (title.isNotEmpty) title, if (author.isNotEmpty) author]
            .join(' / '),
      ));
    }
    if (isbn.isNotEmpty || price.isNotEmpty) {
      items.add(MapEntry(
        'ISBN号/定价',
        [if (isbn.isNotEmpty) isbn, if (price.isNotEmpty) price].join(' / '),
      ));
    }
    if (publishInfo.isNotEmpty) {
      items.add(MapEntry('出版项', publishInfo));
    }
    if (subject.isNotEmpty || callNumber.isNotEmpty) {
      items.add(MapEntry(
        '主题词/索书号',
        [if (subject.isNotEmpty) subject, if (callNumber.isNotEmpty) callNumber]
            .join(' / '),
      ));
    }
    if (physicalDesc.isNotEmpty) {
      items.add(MapEntry('载体形态', physicalDesc));
    }
    if (series.isNotEmpty) {
      items.add(MapEntry('丛编项', series));
    }
    if (summary.isNotEmpty) {
      items.add(MapEntry('文摘题要', summary));
    }
    return items;
  }

  String get authorAndResponsibility => author;
  String get isbnAndPrice =>
      [if (isbn.isNotEmpty) isbn, if (price.isNotEmpty) price].join(' / ');
  String get subjectAndCallNumber =>
      [if (subject.isNotEmpty) subject, if (callNumber.isNotEmpty) callNumber]
          .join(' / ');

  int get availableCount => holdings.where((h) => h.isAvailable).length;
  int get totalCount => holdings.length;
}

/// Paginated book search result wrapper.
class LibraryBookSearchResult {
  const LibraryBookSearchResult({
    required this.books,
    required this.totalCount,
    required this.totalPages,
  });

  final List<LibraryBook> books;
  final int totalCount;
  final int totalPages;

  static const empty = LibraryBookSearchResult(
    books: [],
    totalCount: 0,
    totalPages: 0,
  );
}
