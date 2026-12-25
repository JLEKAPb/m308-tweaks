.class public Llocal/m308/tweaks/ShapeChanged;
.super Landroid/content/BroadcastReceiver;
.source "ShapeChanged.java"


.method public constructor <init>()V
    .locals 0
    invoke-direct {p0}, Landroid/content/BroadcastReceiver;-><init>()V
    return-void
.end method

.method public onReceive(Landroid/content/Context;Landroid/content/Intent;)V
    .locals 0
    invoke-static {p1}, Llocal/m308/tweaks/TweaksWidget;->refresh(Landroid/content/Context;)V
    return-void
.end method
