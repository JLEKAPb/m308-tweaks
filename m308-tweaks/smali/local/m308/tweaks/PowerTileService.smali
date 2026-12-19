.class public Llocal/m308/tweaks/PowerTileService;
.super Landroid/service/quicksettings/TileService;
.source "PowerTileService.java"


.method public constructor <init>()V
    .locals 0

    invoke-direct {p0}, Landroid/service/quicksettings/TileService;-><init>()V

    return-void
.end method

# String run(String args): runs "su -c 'sh .../power.sh <args>'" and returns its first output line, "" on any failure
.method private static run(Ljava/lang/String;)Ljava/lang/String;
    .locals 6

    :try_start
    new-instance v0, Ljava/lang/StringBuilder;

    invoke-direct {v0}, Ljava/lang/StringBuilder;-><init>()V

    const-string v1, "sh /data/adb/modules/m308_tweaks/power.sh "

    invoke-virtual {v0, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v0, p0}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    const-string v1, " 2>/dev/null"

    invoke-virtual {v0, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v0

    const/4 v1, 0x3

    new-array v1, v1, [Ljava/lang/String;

    const/4 v2, 0x0

    const-string v3, "su"

    aput-object v3, v1, v2

    const/4 v2, 0x1

    const-string v3, "-c"

    aput-object v3, v1, v2

    const/4 v2, 0x2

    aput-object v0, v1, v2

    invoke-static {}, Ljava/lang/Runtime;->getRuntime()Ljava/lang/Runtime;

    move-result-object v2

    invoke-virtual {v2, v1}, Ljava/lang/Runtime;->exec([Ljava/lang/String;)Ljava/lang/Process;

    move-result-object v2

    new-instance v3, Ljava/io/BufferedReader;

    new-instance v4, Ljava/io/InputStreamReader;

    invoke-virtual {v2}, Ljava/lang/Process;->getInputStream()Ljava/io/InputStream;

    move-result-object v5

    invoke-direct {v4, v5}, Ljava/io/InputStreamReader;-><init>(Ljava/io/InputStream;)V

    invoke-direct {v3, v4}, Ljava/io/BufferedReader;-><init>(Ljava/io/Reader;)V

    invoke-virtual {v3}, Ljava/io/BufferedReader;->readLine()Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v2}, Ljava/lang/Process;->waitFor()I
    :try_end
    .catch Ljava/lang/Exception; {:try_start .. :try_end} :empty

    if-nez v3, :done

    :empty
    const-string v3, ""

    :done
    return-object v3
.end method

# void show(String status): status is the first line of "power.sh status" ("battery powersave 156000")
.method private show(Ljava/lang/String;)V
    .locals 3

    invoke-virtual {p0}, Landroid/service/quicksettings/TileService;->getQsTile()Landroid/service/quicksettings/Tile;

    move-result-object v0

    if-eqz v0, :end

    const-string v1, "battery"

    invoke-virtual {p1, v1}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :not_battery

    const-string v1, "CPU: Battery"

    const/4 v2, 0x2

    goto :apply

    :not_battery
    const-string v1, "default"

    invoke-virtual {p1, v1}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :not_default

    const-string v1, "CPU: Default"

    const/4 v2, 0x1

    goto :apply

    :not_default
    const-string v1, "performance"

    invoke-virtual {p1, v1}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :unknown

    const-string v1, "CPU: Max perf"

    const/4 v2, 0x2

    goto :apply

    :unknown
    const-string v1, "CPU: no root"

    const/4 v2, 0x0

    :apply
    invoke-virtual {v0, v1}, Landroid/service/quicksettings/Tile;->setLabel(Ljava/lang/CharSequence;)V

    invoke-virtual {v0, v2}, Landroid/service/quicksettings/Tile;->setState(I)V

    invoke-virtual {v0}, Landroid/service/quicksettings/Tile;->updateTile()V

    :end
    return-void
.end method

.method public work(Z)V
    .locals 4

    if-eqz p1, :status_only

    const-string v0, "status"

    invoke-static {v0}, Llocal/m308/tweaks/PowerTileService;->run(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    const-string v1, "battery"

    invoke-virtual {v0, v1}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :not_battery

    const-string v1, "set default"

    goto :go

    :not_battery
    const-string v1, "default"

    invoke-virtual {v0, v1}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :not_default

    const-string v1, "set performance"

    goto :go

    :not_default
    const-string v1, "set battery"

    :go
    invoke-static {v1}, Llocal/m308/tweaks/PowerTileService;->run(Ljava/lang/String;)Ljava/lang/String;

    :status_only
    const-string v0, "status"

    invoke-static {v0}, Llocal/m308/tweaks/PowerTileService;->run(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    invoke-direct {p0, v0}, Llocal/m308/tweaks/PowerTileService;->show(Ljava/lang/String;)V

    return-void
.end method

# su and power.sh can take a while: never on the main thread
.method private start(Z)V
    .locals 2

    new-instance v0, Ljava/lang/Thread;

    new-instance v1, Llocal/m308/tweaks/PowerTileService$Task;

    invoke-direct {v1, p0, p1}, Llocal/m308/tweaks/PowerTileService$Task;-><init>(Llocal/m308/tweaks/PowerTileService;Z)V

    invoke-direct {v0, v1}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;)V

    invoke-virtual {v0}, Ljava/lang/Thread;->start()V

    return-void
.end method

.method public onStartListening()V
    .locals 1

    const/4 v0, 0x0

    invoke-direct {p0, v0}, Llocal/m308/tweaks/PowerTileService;->start(Z)V

    return-void
.end method

# tap: battery -> default -> performance -> battery
.method public onClick()V
    .locals 1

    const/4 v0, 0x1

    invoke-direct {p0, v0}, Llocal/m308/tweaks/PowerTileService;->start(Z)V

    return-void
.end method
