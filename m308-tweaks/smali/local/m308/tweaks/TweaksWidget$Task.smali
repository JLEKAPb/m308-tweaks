.class Llocal/m308/tweaks/TweaksWidget$Task;
.super Ljava/lang/Object;
.source "TweaksWidget.java"

.implements Ljava/lang/Runnable;


.field private final context:Landroid/content/Context;

.field private final command:Ljava/lang/String;

.field private final result:Landroid/content/BroadcastReceiver$PendingResult;


.method constructor <init>(Landroid/content/Context;Ljava/lang/String;Landroid/content/BroadcastReceiver$PendingResult;)V
    .locals 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V
    iput-object p1, p0, Llocal/m308/tweaks/TweaksWidget$Task;->context:Landroid/content/Context;
    iput-object p2, p0, Llocal/m308/tweaks/TweaksWidget$Task;->command:Ljava/lang/String;
    iput-object p3, p0, Llocal/m308/tweaks/TweaksWidget$Task;->result:Landroid/content/BroadcastReceiver$PendingResult;
    return-void
.end method

# first output line of "su -c 'sh .../widget.sh <command>'", "" on any failure
.method private output()Ljava/lang/String;
    .locals 5
    :try_start
    const-string v0, "sh /data/adb/modules/m308_tweaks/widget.sh "
    iget-object v1, p0, Llocal/m308/tweaks/TweaksWidget$Task;->command:Ljava/lang/String;
    invoke-virtual {v0, v1}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v0
    const-string v1, "su"
    const-string v2, "-c"
    filled-new-array {v1, v2, v0}, [Ljava/lang/String;
    move-result-object v0
    invoke-static {}, Ljava/lang/Runtime;->getRuntime()Ljava/lang/Runtime;
    move-result-object v1
    invoke-virtual {v1, v0}, Ljava/lang/Runtime;->exec([Ljava/lang/String;)Ljava/lang/Process;
    move-result-object v1
    new-instance v2, Ljava/io/InputStreamReader;
    invoke-virtual {v1}, Ljava/lang/Process;->getInputStream()Ljava/io/InputStream;
    move-result-object v3
    invoke-direct {v2, v3}, Ljava/io/InputStreamReader;-><init>(Ljava/io/InputStream;)V
    new-instance v3, Ljava/io/BufferedReader;
    invoke-direct {v3, v2}, Ljava/io/BufferedReader;-><init>(Ljava/io/Reader;)V
    invoke-virtual {v3}, Ljava/io/BufferedReader;->readLine()Ljava/lang/String;
    move-result-object v4
    invoke-virtual {v1}, Ljava/lang/Process;->waitFor()I
    :try_end
    .catch Ljava/lang/Exception; {:try_start .. :try_end} :failed
    if-eqz v4, :failed
    return-object v4
    :failed
    const-string v4, ""
    return-object v4
.end method

# id of a resource of this app by name
.method private id(Ljava/lang/String;Ljava/lang/String;)I
    .locals 3
    iget-object v0, p0, Llocal/m308/tweaks/TweaksWidget$Task;->context:Landroid/content/Context;
    invoke-virtual {v0}, Landroid/content/Context;->getResources()Landroid/content/res/Resources;
    move-result-object v1
    invoke-virtual {v0}, Landroid/content/Context;->getPackageName()Ljava/lang/String;
    move-result-object v2
    invoke-virtual {v1, p1, p2, v2}, Landroid/content/res/Resources;->getIdentifier(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)I
    move-result v0
    return v0
.end method

.method public run()V
    .locals 14
    iget-object v0, p0, Llocal/m308/tweaks/TweaksWidget$Task;->context:Landroid/content/Context;
    invoke-direct {p0}, Llocal/m308/tweaks/TweaksWidget$Task;->output()Ljava/lang/String;
    move-result-object v1
    const-string v2, ";"
    invoke-virtual {v1, v2}, Ljava/lang/String;->split(Ljava/lang/String;)[Ljava/lang/String;
    move-result-object v1

    new-instance v2, Landroid/widget/RemoteViews;
    invoke-virtual {v0}, Landroid/content/Context;->getPackageName()Ljava/lang/String;
    move-result-object v3
    const-string v4, "widget"
    const-string v5, "layout"
    invoke-direct {p0, v4, v5}, Llocal/m308/tweaks/TweaksWidget$Task;->id(Ljava/lang/String;Ljava/lang/String;)I
    move-result v4
    invoke-direct {v2, v3, v4}, Landroid/widget/RemoteViews;-><init>(Ljava/lang/String;I)V

    const-string v3, "anim"
    const-string v4, "charge"
    const-string v5, "modem"
    const-string v6, "cpu"
    filled-new-array {v3, v4, v5, v6}, [Ljava/lang/String;
    move-result-object v3

    # v4 = cell index
    const/4 v4, 0x0
    :cell
    const/4 v5, 0x4
    if-ge v4, v5, :done
    aget-object v5, v3, v4

    const-string v6, "cell_"
    invoke-virtual {v6, v5}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v6
    const-string v7, "id"
    invoke-direct {p0, v6, v7}, Llocal/m308/tweaks/TweaksWidget$Task;->id(Ljava/lang/String;Ljava/lang/String;)I
    move-result v6

    # tap: TOGGLE with this key (the request code keeps the four intents apart)
    new-instance v7, Landroid/content/Intent;
    const-class v8, Llocal/m308/tweaks/TweaksWidget;
    invoke-direct {v7, v0, v8}, Landroid/content/Intent;-><init>(Landroid/content/Context;Ljava/lang/Class;)V
    const-string v8, "local.m308.tweaks.TOGGLE"
    invoke-virtual {v7, v8}, Landroid/content/Intent;->setAction(Ljava/lang/String;)Landroid/content/Intent;
    const-string v8, "key"
    invoke-virtual {v7, v8, v5}, Landroid/content/Intent;->putExtra(Ljava/lang/String;Ljava/lang/String;)Landroid/content/Intent;
    const/high16 v8, 0x8000000
    invoke-static {v0, v4, v7, v8}, Landroid/app/PendingIntent;->getBroadcast(Landroid/content/Context;ILandroid/content/Intent;I)Landroid/app/PendingIntent;
    move-result-object v7
    invoke-virtual {v2, v6, v7}, Landroid/widget/RemoteViews;->setOnClickPendingIntent(ILandroid/app/PendingIntent;)V

    # state "Name:value:highlight"; without it (no root or no module) the layout's own name stays
    array-length v7, v1
    const/4 v8, 0x5
    if-ne v7, v8, :next
    aget-object v7, v1, v4
    const-string v8, ":"
    invoke-virtual {v7, v8}, Ljava/lang/String;->split(Ljava/lang/String;)[Ljava/lang/String;
    move-result-object v7
    array-length v8, v7
    const/4 v9, 0x3
    if-ne v8, v9, :next

    const/4 v8, 0x0
    aget-object v9, v7, v8
    const-string v10, "\n"
    invoke-virtual {v9, v10}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v9
    const/4 v10, 0x1
    aget-object v10, v7, v10
    invoke-virtual {v9, v10}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v9
    const-string v10, "text_"
    invoke-virtual {v10, v5}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v10
    const-string v11, "id"
    invoke-direct {p0, v10, v11}, Llocal/m308/tweaks/TweaksWidget$Task;->id(Ljava/lang/String;Ljava/lang/String;)I
    move-result v10
    invoke-virtual {v2, v10, v9}, Landroid/widget/RemoteViews;->setTextViewText(ILjava/lang/CharSequence;)V

    const/4 v9, 0x2
    aget-object v9, v7, v9
    const-string v10, "1"
    invoke-virtual {v10, v9}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v9

    const/4 v10, 0x4
    aget-object v10, v1, v10
    invoke-static {v10, v9}, Llocal/m308/tweaks/TweaksWidget$Shape;->bitmap(Ljava/lang/String;Z)Landroid/graphics/Bitmap;
    move-result-object v9

    const-string v10, "bg_"
    invoke-virtual {v10, v5}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v10
    const-string v11, "id"
    invoke-direct {p0, v10, v11}, Llocal/m308/tweaks/TweaksWidget$Task;->id(Ljava/lang/String;Ljava/lang/String;)I
    move-result v10
    invoke-virtual {v2, v10, v9}, Landroid/widget/RemoteViews;->setImageViewBitmap(ILandroid/graphics/Bitmap;)V

    :next
    add-int/lit8 v4, v4, 0x1
    goto :cell

    :done
    invoke-static {v0}, Landroid/appwidget/AppWidgetManager;->getInstance(Landroid/content/Context;)Landroid/appwidget/AppWidgetManager;
    move-result-object v3
    new-instance v4, Landroid/content/ComponentName;
    const-class v5, Llocal/m308/tweaks/TweaksWidget;
    invoke-direct {v4, v0, v5}, Landroid/content/ComponentName;-><init>(Landroid/content/Context;Ljava/lang/Class;)V
    invoke-virtual {v3, v4, v2}, Landroid/appwidget/AppWidgetManager;->updateAppWidget(Landroid/content/ComponentName;Landroid/widget/RemoteViews;)V
    iget-object v3, p0, Llocal/m308/tweaks/TweaksWidget$Task;->result:Landroid/content/BroadcastReceiver$PendingResult;
    invoke-virtual {v3}, Landroid/content/BroadcastReceiver$PendingResult;->finish()V
    return-void
.end method
