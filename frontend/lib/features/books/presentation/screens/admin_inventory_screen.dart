import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:library_management_system/core/constants/app_colors.dart';

import '../../domain/entities/book.dart';
import '../../../library/presentation/providers/library_service.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/error/api_exception.dart';
import '../../domain/usecases/create_book.dart';
import '../../domain/usecases/delete_book.dart';
import '../../domain/usecases/get_categories.dart';
import '../../domain/usecases/update_book.dart';
import '../widgets/add_book_dialog.dart';
import '../widgets/edit_book_dialog.dart';

class AdminInventoryScreen extends StatefulWidget {
  const AdminInventoryScreen({super.key});

  @override
  State<AdminInventoryScreen> createState() => _AdminInventoryScreenState();
} 

class _AdminInventoryScreenState extends State<AdminInventoryScreen> {
  final CreateBook _createBookUseCase = injector.createBook;
  final UpdateBook _updateBookUseCase = injector.updateBook;
  final DeleteBook _deleteBookUseCase = injector.deleteBook;
  final GetCategories _getCategoriesUseCase = injector.getCategories;
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _selectedInventoryFilter = 'all';
  int _currentPage = 0;
  static const int _pageSize = 10;

  static const Color primaryBlue = AppColors.primaryAccent;
  static const Color darkBlue = AppColors.primaryAccent;
  static const Color textDark = AppColors.textStrong;
  static const Color textMuted = AppColors.textMuted;
  static const Color borderColor = AppColors.divider;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =========================================================
  // SEARCH AND FILTER
  // =========================================================

  void _performSearch() {
    setState(() {
      _searchQuery = _searchController.text.trim();
      _currentPage = 0;
    });

    FocusScope.of(context).unfocus();
  }

  void _clearSearch() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _currentPage = 0;
    });
  }

  void _selectInventoryFilter(String filter) {
    setState(() {
      _selectedInventoryFilter = filter;
      _currentPage = 0;

      if (filter == 'all') {
        _searchController.clear();
        _searchQuery = '';
      }
    });
  }

  // =========================================================
  // ADD NEW BOOK DIALOG
  // =========================================================

  Future<void> _showAddBookDialog() async {
    try {
      final List<dynamic> categories = await _getCategoriesUseCase();

      if (!mounted) return;

      if (categories.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No categories found. Please add a category first.',
            ),
            backgroundColor: AppColors.orange,
          ),
        );
        return;
      }

      final bool? result = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AddBookDialog(
          categories: categories,
          createBook: _createBookUseCase,
          lookupBook: injector.lookupBookByIsbn,
        ),
      );

      if (result == true && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(
                    Icons.check_circle,
                    color: AppColors.white,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Book and physical copies added successfully!',
                    ),
                  ),
                ],
              ),
              backgroundColor: AppColors.green,
              duration: Duration(seconds: 4),
              behavior: SnackBarBehavior.floating,
            ),
          );

        try {
          await context.read<LibraryService>().loadBooksFromApi();
        } catch (error) {
          debugPrint('Inventory refresh failed: $error');
        }
      }
    } on ApiException catch (error) {
      // The server refused to list categories.
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          backgroundColor: AppColors.red,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $error'),
          backgroundColor: AppColors.red,
        ),
      );
    }
  }

  Future<void> _editBook(Book book) async {
    try {
      final categories = await _getCategoriesUseCase();

      if (!mounted) return;
      if (categories.isEmpty) {
        _showInventoryMessage(
          'No categories found. Please add a category first.',
          color: AppColors.orange,
        );
        return;
      }

      final updated = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => EditBookDialog(
          book: book,
          categories: categories,
          updateBook: _updateBookUseCase,
        ),
      );

      if (updated != true || !mounted) return;

      try {
        await context.read<LibraryService>().loadBooksFromApi();
        if (!mounted) return;
        _showInventoryMessage('Book updated successfully.');
      } catch (error) {
        if (!mounted) return;
        _showInventoryMessage(
          'Book updated, but the inventory could not refresh: $error',
          color: AppColors.orange,
        );
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      _showInventoryMessage(error.message, color: AppColors.red);
    } catch (error) {
      if (!mounted) return;
      _showInventoryMessage('Could not edit book: $error', color: AppColors.red);
    }
  }

  Future<void> _deleteBook(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete book permanently?'),
        content: Text(
          'Deleting "${book.title}" will also permanently delete its physical '
          'copies, reservations, and borrowing history. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: AppColors.white,
            ),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _deleteBookUseCase(book.id);
      if (!mounted) return;

      try {
        await context.read<LibraryService>().loadBooksFromApi();
        if (!mounted) return;
        _showInventoryMessage('Book deleted successfully.');
      } catch (error) {
        if (!mounted) return;
        _showInventoryMessage(
          'Book deleted, but the inventory could not refresh: $error',
          color: AppColors.orange,
        );
      }
    } catch (error) {
      if (!mounted) return;
      _showInventoryMessage('Could not delete book: $error', color: AppColors.red);
    }
  }

  void _showInventoryMessage(String message, {Color color = AppColors.green}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: color,
        ),
      );
  }

  // =========================================================
  // MAIN INVENTORY SCREEN
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final libraryService = context.watch<LibraryService>();
    final List<Book> books = libraryService.books;

    // SEARCH + SELECTED CARD FILTER
    final List<Book> filteredBooks = books.where((book) {
      final query = _searchQuery.toLowerCase();

      final matchesSearch = book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query) ||
          book.isbn.toLowerCase().contains(query) ||
          book.category.toLowerCase().contains(query);

      bool matchesFilter = true;

      if (_selectedInventoryFilter == 'available') {
        final hasCopiesOnLoan =
            book.totalCopies > book.availableCopies + book.reservedCopies;
        matchesFilter = book.availableCopies > 0 && !hasCopiesOnLoan;
      } else if (_selectedInventoryFilter == 'onLoan') {
        matchesFilter =
            book.totalCopies > book.availableCopies + book.reservedCopies;
      }

      return matchesSearch && matchesFilter;
    }).toList();

    final int inventoryPageCount =
        (filteredBooks.length / _pageSize).ceil();
    final int safeInventoryPage =
        inventoryPageCount == 0 ? 0 : _currentPage.clamp(0, inventoryPageCount - 1).toInt();
    final List<Book> pageBooks = filteredBooks
        .skip(safeInventoryPage * _pageSize)
        .take(_pageSize)
        .toList();

    // INVENTORY STATISTICS
    final int totalBooks = books.length;

    final int totalCopies = books.fold(
      0,
      (sum, book) => sum + book.totalCopies,
    );

    final int availableCopies = books.fold(
      0,
      (sum, book) => sum + book.availableCopies,
    );

    final int reservedCopies = books.fold(
      0,
      (sum, book) => sum + book.reservedCopies,
    );

    final int onLoan = totalCopies - availableCopies - reservedCopies;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // HEADER
          LayoutBuilder(
            builder: (context, constraints) {
              final bool compact = constraints.maxWidth < 750;

              final headerContent = Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.accentSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.menu_book,
                      color: darkBlue,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Book Inventory',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: textDark,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Manage book titles, authors, categories, physical copies, shelf locations, and availability status.',
                          style: TextStyle(
                            fontSize: 13,
                            color: textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final addButton = _HoverActionButton(
                label: 'Add New Book',
                icon: Icons.add,
                onPressed: _showAddBookDialog,
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    headerContent,
                    const SizedBox(height: 16),
                    addButton,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: headerContent),
                  const SizedBox(width: 12),
                  addButton,
                ],
              );
            },
          ),

          const SizedBox(height: 20),

          // SEARCH BAR
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.containerSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final bool compact = constraints.maxWidth < 500;

                final searchField = TextField(
                  controller: _searchController,

                  // IMMEDIATE SEARCH WHILE TYPING
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value.trim();
                      _currentPage = 0;
                    });
                  },

                  onSubmitted: (_) => _performSearch(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 20,
                      color: AppColors.textSubtle,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: textMuted,
                            ),
                            tooltip: 'Clear search',
                            onPressed: _clearSearch,
                          )
                        : null,
                    hintText: 'Search by title, author, ISBN, category...',
                    hintStyle: const TextStyle(
                      color: AppColors.textPrimary
                    ),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                );

                final searchButton = _HoverActionButton(
                  label: 'Search',
                  icon: Icons.search,
                  onPressed: _performSearch,
                );

                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: searchButton,
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 12),
                    searchButton,
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 20),

          // INTERACTIVE STATISTICS CARDS
          LayoutBuilder(
            builder: (context, constraints) {
              final bool isNarrow = constraints.maxWidth < 900;

              final cards = [
                _buildStatCard(
                  title: 'Total Books',
                  count: totalBooks.toString(),
                  subtitle: 'titles in collection',
                  icon: Icons.book,
                  color: AppColors.primaryAccent,
                  bg: AppColors.accentSurface,
                  selected: _selectedInventoryFilter == 'all',
                  onTap: () => _selectInventoryFilter('all'),
                ),
                _buildStatCard(
                  title: 'Total Copies Available',
                  count: availableCopies.toString(),
                  subtitle: 'available for loan',
                  icon: Icons.check_circle_outline,
                  color: const Color(0xFF10B981),
                  bg: AppColors.successSurface,
                  selected: _selectedInventoryFilter == 'available',
                  onTap: () => _selectInventoryFilter('available'),
                ),
                _buildStatCard(
                  title: 'On Loan',
                  count: onLoan.toString(),
                  subtitle: 'not currently available',
                  icon: Icons.description_outlined,
                  color: const Color(0xFFF59E0B),
                  bg: const Color(0xFFFEF3C7),
                  selected: _selectedInventoryFilter == 'onLoan',
                  onTap: () => _selectInventoryFilter('onLoan'),
                ),
              ];

              if (isNarrow) {
                return GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 2.5,
                  children: cards,
                );
              }

              return Row(
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    Expanded(child: cards[i]),
                    if (i != cards.length - 1) const SizedBox(width: 12),
                  ],
                ],
              );
            },
          ),

          const SizedBox(height: 12),

          // INVENTORY TABLE
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.containerSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Book Inventory List',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: textDark,
                          ),
                        ),
                      ),
                      Text(
                        'Showing ${filteredBooks.isEmpty ? 0 : safeInventoryPage * _pageSize + 1}-'
                            '${(safeInventoryPage * _pageSize + pageBooks.length)} '
                            'of ${filteredBooks.length}',
                        style: const TextStyle(
                          color: textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                if (libraryService.isLoadingBooks)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (libraryService.booksError != null)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppColors.red,
                          size: 40,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Could not load books: ${libraryService.booksError}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.red),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () {
                            libraryService.loadBooksFromApi();
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try Again'),
                        ),
                      ],
                    ),
                  )
                else if (filteredBooks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.menu_book_outlined,
                          size: 48,
                          color: AppColors.textSubtle,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          books.isEmpty
                              ? 'No books found in the database.'
                              : 'No books match the selected filter or search.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: textMuted,
                            fontSize: 14,
                          ),
                        ),
                        if (_searchQuery.isNotEmpty ||
                            _selectedInventoryFilter != 'all') ...[
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                                _searchQuery = '';
                                _selectedInventoryFilter = 'all';
                              });
                            },
                            icon: const Icon(Icons.clear),
                            label: const Text('Clear Filters'),
                          ),
                        ],
                      ],
                    ),
                  )
                else
        LayoutBuilder(
    builder: (context, constraints) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(
              AppColors.background,
            ),
            headingTextStyle: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.textMuted, // Or your preferred header text color
            ),
            dataTextStyle: const TextStyle(
              fontSize: 12,
              color: AppColors.black, // Or your preferred body text color
            ),
            columnSpacing: 16,
            horizontalMargin: 16,
            dataRowMinHeight: 48,
            dataRowMaxHeight: 64,
            columns: const [
              DataColumn(label: Text('TITLE')),
              DataColumn(label: Text('AUTHOR')),
              DataColumn(label: Text('ISBN')),
              DataColumn(label: Text('CATEGORY')),
              DataColumn(label: Text('TOTAL')),
              DataColumn(label: Text('AVAILABLE')),
              DataColumn(label: Text('STATUS')),
              DataColumn(label: Text('LOCATION')),
              DataColumn(label: Text('ACTIONS')),
            ],
            rows: pageBooks.map((book) {
              final bool isAvailable = book.availableCopies > 0;
              final String status = isAvailable ? 'Available' : 'Unavailable';

              return DataRow(
                cells: [
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 200),
                      child: Text(
                        book.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: primaryBlue,
                          fontWeight: FontWeight.bold
                          
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: Text(
                        book.author,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.textPrimary,fontWeight: FontWeight.bold)
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      book.isbn,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold
                      ),
                    ),
                  ),
                  DataCell(Text(book.category,style: TextStyle(color: AppColors.textPrimary,fontWeight: FontWeight.bold))),
                  DataCell(Text(book.totalCopies.toString(),style: TextStyle(color: AppColors.textPrimary,fontWeight: FontWeight.bold))),
                  DataCell(Text(book.availableCopies.toString(),style: TextStyle(color: AppColors.textPrimary,fontWeight: FontWeight.bold))),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isAvailable
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          color: isAvailable
                              ? const Color(0xFF166534)
                              : AppColors.errorDark,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  DataCell(Text(book.location,style: TextStyle(color: AppColors.textPrimary,fontWeight: FontWeight.bold))),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit book',
                          iconSize: 18,
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                          onPressed: () => _editBook(book),
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: primaryBlue,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete book',
                          iconSize: 18,
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                          onPressed: () => _deleteBook(book),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      );
    },
  ),
                if (filteredBooks.isNotEmpty)
                  _buildInventoryPagination(
                    currentPage: safeInventoryPage,
                    pageCount: inventoryPageCount,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildInventoryPagination({
    required int currentPage,
    required int pageCount,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            'Page ${currentPage + 1} of $pageCount',
            style: const TextStyle(color: textMuted, fontSize: 12),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: currentPage > 0
                ? () => setState(() => _currentPage--)
                : null,
            child: const Text('Previous'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: currentPage + 1 < pageCount
                ? () => setState(() => _currentPage++)
                : null,
            child: const Text('Next'),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // INTERACTIVE STATISTICS CARD
  // =========================================================

  Widget _buildStatCard({
    required String title,
    required String count,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color bg,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return _InteractiveStatCard(
      title: title,
      count: count,
      subtitle: subtitle,
      icon: icon,
      color: color,
      backgroundColor: bg,
      selected: selected,
      onTap: onTap,
    );
  }
}

// =============================================================
// INTERACTIVE STATISTICS CARD WITH HOVER ANIMATION
// =============================================================

class _InteractiveStatCard extends StatefulWidget {
  final String title;
  final String count;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final bool selected;
  final VoidCallback onTap;

  const _InteractiveStatCard({
    required this.title,
    required this.count,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_InteractiveStatCard> createState() => _InteractiveStatCardState();
}

class _InteractiveStatCardState extends State<_InteractiveStatCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final bool highlighted = _isHovered || widget.selected;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        setState(() => _isHovered = true);
      },
      onExit: (_) {
        setState(() => _isHovered = false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(
          0,
          _isHovered ? -4 : 0,
          0,
        ),
        decoration: BoxDecoration(
          color: AppColors.containerSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlighted ? AppColors.white : AppColors.divider,
            width: 1,
          ),
          boxShadow: highlighted
              ? [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Material(
          color: AppColors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: widget.backgroundColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      widget.icon,
                      color: widget.color,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSubtle,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.count,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          widget.subtitle,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (highlighted)
                    Icon(
                      widget.selected
                          ? Icons.check_circle
                          : Icons.arrow_forward_ios,
                      size: 15,
                      color: widget.color,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// REUSABLE ANIMATED HOVER BUTTON
// =============================================================

class _HoverActionButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color backgroundColor;
  final Color foregroundColor;

  const _HoverActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  })  : backgroundColor = AppColors.primaryAccent,
        foregroundColor = AppColors.white;

  @override
  State<_HoverActionButton> createState() => _HoverActionButtonState();
}

class _HoverActionButtonState extends State<_HoverActionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        setState(() => _isHovered = true);
      },
      onExit: (_) {
        setState(() => _isHovered = false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(
          0,
          _isHovered ? -3 : 0,
          0,
        ),
        decoration: BoxDecoration(
          color: widget.backgroundColor,
          borderRadius: BorderRadius.circular(8),
          boxShadow: _isHovered
              ? [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.10),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Material(
          color: AppColors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: widget.onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 12,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    widget.icon,
                    size: 18,
                    color: widget.foregroundColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.label,
                    style: TextStyle(
                      color: widget.foregroundColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
