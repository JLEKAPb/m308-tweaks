.class public Llocal/m308/tweaks/WarmupReceiver;
.super Landroid/content/BroadcastReceiver;
.source "WarmupReceiver.java"

# BroadcastReceiver for audio warm-up at boot
# Action: local.m308.tweaks.WARMUP
# Plays 0.4s of silence through 192 kHz AudioTrack to wake up audio HAL

.method public constructor <init>()V
    .locals 0

    invoke-direct {p0}, Landroid/content/BroadcastReceiver;-><init>()V

    return-void
.end method

.method public onReceive(Landroid/content/Context; Landroid/content/Intent;)V
    .locals 15
    .param p1, "context"    # Landroid/content/Context;
    .param p2, "intent"     # Landroid/content/Intent;

    # Start warm-up in a new thread to not block the broadcast
    new-instance v0, Ljava/lang/Thread;

    new-instance v1, Llocal/m308/tweaks/WarmupReceiver$1;

    invoke-direct {v1, p0, p1}, Llocal/m308/tweaks/WarmupReceiver$1;-><init>(Llocal/m308/tweaks/WarmupReceiver; Landroid/content/Context;)V

    invoke-direct {v0, v1}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;)V

    invoke-virtual {v0}, Ljava/lang/Thread;->start()V

    return-void
.end method

