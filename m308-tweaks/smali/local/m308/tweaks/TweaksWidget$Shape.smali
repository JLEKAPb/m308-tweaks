.class Llocal/m308/tweaks/TweaksWidget$Shape;
.super Ljava/lang/Object;
.source "TweaksWidget.java"


# a button background in the shape of the launcher's icons, with a copper rim when highlighted
.method static bitmap(Ljava/lang/String;Z)Landroid/graphics/Bitmap;
    .locals 8

    const/16 v0, 0x80
    sget-object v1, Landroid/graphics/Bitmap$Config;->ARGB_8888:Landroid/graphics/Bitmap$Config;
    invoke-static {v0, v0, v1}, Landroid/graphics/Bitmap;->createBitmap(IILandroid/graphics/Bitmap$Config;)Landroid/graphics/Bitmap;
    move-result-object v0
    new-instance v1, Landroid/graphics/Canvas;
    invoke-direct {v1, v0}, Landroid/graphics/Canvas;-><init>(Landroid/graphics/Bitmap;)V
    # the paths are drawn in 100 x 100 units
    const v2, 0x3fa3d70a    # 1.28f
    invoke-virtual {v1, v2, v2}, Landroid/graphics/Canvas;->scale(FF)V

    invoke-static {p0}, Llocal/m308/tweaks/TweaksWidget$Shape;->path(Ljava/lang/String;)Landroid/graphics/Path;
    move-result-object v2
    new-instance v3, Landroid/graphics/Paint;
    const/4 v4, 0x1
    invoke-direct {v3, v4}, Landroid/graphics/Paint;-><init>(I)V

    if-eqz p1, :fill
    const v4, -0xc4874
    invoke-virtual {v3, v4}, Landroid/graphics/Paint;->setColor(I)V
    invoke-virtual {v1, v2, v3}, Landroid/graphics/Canvas;->drawPath(Landroid/graphics/Path;Landroid/graphics/Paint;)V
    const v4, 0x3f70a3d7    # 0.94f
    const/high16 v5, 0x42480000    # 50.0f
    invoke-virtual {v1, v4, v4, v5, v5}, Landroid/graphics/Canvas;->scale(FFFF)V

    :fill
    const v4, -0xe3e3e1
    invoke-virtual {v3, v4}, Landroid/graphics/Paint;->setColor(I)V
    invoke-virtual {v1, v2, v3}, Landroid/graphics/Canvas;->drawPath(Landroid/graphics/Path;Landroid/graphics/Paint;)V
    return-object v0
.end method

.method private static path(Ljava/lang/String;)Landroid/graphics/Path;
    .locals 8

    new-instance v0, Landroid/graphics/Path;
    invoke-direct {v0}, Landroid/graphics/Path;-><init>()V
    const/4 v1, 0x0
    const/high16 v2, 0x42480000    # 50.0f
    const/high16 v3, 0x42c80000    # 100.0f
    sget-object v4, Landroid/graphics/Path$Direction;->CW:Landroid/graphics/Path$Direction;

    const-string v5, "square"
    invoke-virtual {v5, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v5
    if-eqz v5, :not_square
    move-object v5, v4
    move v4, v3
    move v2, v1
    invoke-virtual/range {v0 .. v5}, Landroid/graphics/Path;->addRect(FFFFLandroid/graphics/Path$Direction;)V
    return-object v0

    :not_square
    const-string v5, "circle"
    invoke-virtual {v5, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v5
    if-eqz v5, :not_circle
    invoke-virtual {v0, v2, v2, v2, v4}, Landroid/graphics/Path;->addCircle(FFFLandroid/graphics/Path$Direction;)V
    return-object v0

    :not_circle
    const-string v5, "squircle"
    invoke-virtual {v5, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v5
    if-eqz v5, :not_squircle
    invoke-static {v0}, Llocal/m308/tweaks/TweaksWidget$Shape;->squircle(Landroid/graphics/Path;)V
    return-object v0

    :not_squircle
    const-string v5, "teardrop"
    invoke-virtual {v5, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v5
    if-eqz v5, :system
    new-instance v4, Landroid/graphics/RectF;
    invoke-direct {v4, v1, v1, v3, v3}, Landroid/graphics/RectF;-><init>(FFFF)V
    const/high16 v5, 0x43870000    # 270.0f
    const/high16 v6, 0x42b40000    # 90.0f
    invoke-virtual {v0, v4, v5, v6}, Landroid/graphics/Path;->arcTo(Landroid/graphics/RectF;FF)V
    new-instance v5, Landroid/graphics/RectF;
    const/high16 v7, 0x428c0000    # 70.0f
    invoke-direct {v5, v7, v7, v3, v3}, Landroid/graphics/RectF;-><init>(FFFF)V
    invoke-virtual {v0, v5, v1, v6}, Landroid/graphics/Path;->arcTo(Landroid/graphics/RectF;FF)V
    const/high16 v7, 0x43340000    # 180.0f
    invoke-virtual {v0, v4, v6, v7}, Landroid/graphics/Path;->arcTo(Landroid/graphics/RectF;FF)V
    invoke-virtual {v0}, Landroid/graphics/Path;->close()V
    return-object v0

    # "Use system default": the mask Android itself gives to icons
    :system
    new-instance v4, Landroid/graphics/drawable/ColorDrawable;
    invoke-direct {v4}, Landroid/graphics/drawable/ColorDrawable;-><init>()V
    new-instance v5, Landroid/graphics/drawable/AdaptiveIconDrawable;
    invoke-direct {v5, v4, v4}, Landroid/graphics/drawable/AdaptiveIconDrawable;-><init>(Landroid/graphics/drawable/Drawable;Landroid/graphics/drawable/Drawable;)V
    const/4 v4, 0x0
    const/16 v6, 0x64
    invoke-virtual {v5, v4, v4, v6, v6}, Landroid/graphics/drawable/AdaptiveIconDrawable;->setBounds(IIII)V
    invoke-virtual {v5}, Landroid/graphics/drawable/AdaptiveIconDrawable;->getIconMask()Landroid/graphics/Path;
    move-result-object v4
    return-object v4
.end method

.method private static squircle(Landroid/graphics/Path;)V
    .locals 7

    move-object v0, p0
    const v1, 0x42480000
    const v2, 0x00000000
    invoke-virtual {v0, v1, v2}, Landroid/graphics/Path;->moveTo(FF)V
    const v1, 0x41200000
    const v2, 0x00000000
    const v3, 0x00000000
    const v4, 0x41200000
    const v5, 0x00000000
    const v6, 0x42480000
    invoke-virtual/range {v0 .. v6}, Landroid/graphics/Path;->cubicTo(FFFFFF)V
    const v1, 0x00000000
    const v2, 0x42b40000
    const v3, 0x41200000
    const v4, 0x42c80000
    const v5, 0x42480000
    const v6, 0x42c80000
    invoke-virtual/range {v0 .. v6}, Landroid/graphics/Path;->cubicTo(FFFFFF)V
    const v1, 0x42b40000
    const v2, 0x42c80000
    const v3, 0x42c80000
    const v4, 0x42b40000
    const v5, 0x42c80000
    const v6, 0x42480000
    invoke-virtual/range {v0 .. v6}, Landroid/graphics/Path;->cubicTo(FFFFFF)V
    const v1, 0x42c80000
    const v2, 0x41200000
    const v3, 0x42b40000
    const v4, 0x00000000
    const v5, 0x42480000
    const v6, 0x00000000
    invoke-virtual/range {v0 .. v6}, Landroid/graphics/Path;->cubicTo(FFFFFF)V
    invoke-virtual {v0}, Landroid/graphics/Path;->close()V
    return-void
.end method
