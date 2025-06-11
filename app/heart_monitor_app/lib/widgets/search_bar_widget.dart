import 'package:flutter/material.dart';

class SearchBarWidget extends StatefulWidget {
  final Function(String) onSearchChanged;
  final String searchText;
  final bool showSearch;
  final VoidCallback onToggleSearch;

  const SearchBarWidget({
    Key? key,
    required this.onSearchChanged,
    required this.searchText,
    required this.showSearch,
    required this.onToggleSearch,
  }) : super(key: key);

  @override
  State<SearchBarWidget> createState() => _SearchBarWidgetState();
}

class _SearchBarWidgetState extends State<SearchBarWidget> with SingleTickerProviderStateMixin {
  late AnimationController _searchController;
  late Animation<double> _searchWidthAnimation;
  final TextEditingController _searchControllerText = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _searchWidthAnimation = Tween<double>(begin: 48, end: 220).animate(
      CurvedAnimation(parent: _searchController, curve: Curves.easeInOut),
    );

    if (widget.showSearch) {
      _searchController.forward();
    }

    _searchControllerText.addListener(() {
      widget.onSearchChanged(_searchControllerText.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchControllerText.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SearchBarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showSearch != oldWidget.showSearch) {
      if (widget.showSearch) {
        _searchController.forward();
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            _focusNode.requestFocus();
          }
        });
      } else {
        _searchController.reverse();
        _focusNode.unfocus();
        _searchControllerText.clear();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _searchWidthAnimation,
      builder: (context, child) {
        return Container(
          width: _searchWidthAnimation.value,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.search, color: Color(0xFFFF4C4C)),
                onPressed: widget.onToggleSearch,
              ),
              if (widget.showSearch)
                Expanded(
                  child: TextField(
                    controller: _searchControllerText,
                    focusNode: _focusNode,
                    decoration: const InputDecoration(
                      hintText: 'Search...',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
} 