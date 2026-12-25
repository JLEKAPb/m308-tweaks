.class public Llocal/m308/tweaks/TweaksWidget;
.super Landroid/appwidget/AppWidgetProvider;
.source "TweaksWidget.java"


.method public constructor <init>()V
    .locals 0
    invoke-direct {p0}, Landroid/appwidget/AppWidgetProvider;-><init>()V
    return-void
.end method

# tells the placed widgets to read the settings again
.method static refresh(Landroid/content/Context;)V
    .locals 3
    new-instance v0, Landroid/content/Intent;
    const-class v1, Llocal/m308/tweaks/TweaksWidget;
    invoke-direct {v0, p0, v1}, Landroid/content/Intent;-><init>(Landroid/content/Context;Ljava/lang/Class;)V
    const-string v2, "local.m308.tweaks.REFRESH"
    invoke-virtual {v0, v2}, Landroid/content/Intent;->setAction(Ljava/lang/String;)Landroid/content/Intent;
    invoke-virtual {p0, v0}, Landroid/content/Context;->sendBroadcast(Landroid/content/Intent;)V
    return-void
.end method

# a tap sends TOGGLE with the key of the cell; everything else (update, refresh) only reads the state
.method public onReceive(Landroid/content/Context;Landroid/content/Intent;)V
    .locals 5
    const-string v0, "key"
    invoke-virtual {p2, v0}, Landroid/content/Intent;->getStringExtra(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v0
    if-nez v0, :toggle
    const-string v0, "status"
    goto :run
    :toggle
    const-string v1, "toggle "
    invoke-virtual {v1, v0}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v0
    :run
    invoke-virtual {p0}, Llocal/m308/tweaks/TweaksWidget;->goAsync()Landroid/content/BroadcastReceiver$PendingResult;
    move-result-object v1
    invoke-virtual {p1}, Landroid/content/Context;->getApplicationContext()Landroid/content/Context;
    move-result-object v2
    new-instance v3, Llocal/m308/tweaks/TweaksWidget$Task;
    invoke-direct {v3, v2, v0, v1}, Llocal/m308/tweaks/TweaksWidget$Task;-><init>(Landroid/content/Context;Ljava/lang/String;Landroid/content/BroadcastReceiver$PendingResult;)V
    new-instance v4, Ljava/lang/Thread;
    invoke-direct {v4, v3}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;)V
    invoke-virtual {v4}, Ljava/lang/Thread;->start()V
    return-void
.end method
