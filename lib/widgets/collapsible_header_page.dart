import 'package:flutter/material.dart';
import 'package:carris_motorista/theme/colors.dart';

class CollapsibleHeaderPage extends StatelessWidget {
  final Widget content;
  final double expandedHeight;
  final double collapsedHeight;
  final String imageUrl;
  final bool showBackButton;

  const CollapsibleHeaderPage({
    super.key,
    required this.content,
    this.expandedHeight = 0.5,
    this.collapsedHeight = 0.1,
    this.imageUrl =
        'https://i0.wp.com/diariodotransporte.com.br/wp-content/uploads/2019/03/autocarros.jpg',
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final maxHeight = constraints.maxHeight;
          final isKeyboardVisible =
              MediaQuery.of(context).viewInsets.bottom > 0;
          final expandedHeaderHeight = isKeyboardVisible
              ? maxHeight * collapsedHeight
              : maxHeight * expandedHeight;

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: expandedHeaderHeight,
                collapsedHeight: maxHeight *
                    (collapsedHeight < kToolbarHeight / maxHeight
                        ? kToolbarHeight / maxHeight
                        : collapsedHeight),
                pinned: true,
                elevation: 0,
                backgroundColor: Colors.transparent,
                leading: showBackButton
                    ? IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () {
                          Navigator.pop(context);
                        },
                      )
                    : null,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.gradientStart.withOpacity(0.9),
                              AppColors.gradientEnd,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.8],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.2),
                        spreadRadius: 5,
                        blurRadius: 10,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: content,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
