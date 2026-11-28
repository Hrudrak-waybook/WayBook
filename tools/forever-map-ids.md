# WoW Forever map ids

Every continent and zone id the Forever client knows, read from the client
itself on 2026-11-27 rather than taken from the Retail id table. Forever runs
interface 16001 and keeps the vanilla map shape, so four of these do not match
Retail: Stranglethorn Vale is one zone at 1434 where Retail splits it, Loch
Modan is 1432 where Retail puts Redridge, and Redridge sits at 1433.

Needed whenever something writes `WayBookDB.waypoints`, which is keyed by
uiMapID, or a `map:` line in a waypoint list. Guessing from the modern table
files waypoints under the wrong zone.

How it was read, pasted into the game's chat box and followed by `/reload`,
which leaves the table in the character's saved variables:

    /run WayBookDB.zd={} for i=1,2500 do local m=C_Map.GetMapInfo(i) if m and (m.mapType==2 or m.mapType==3) then WayBookDB.zd[i]=m.name end end

Eastern Kingdoms and Kalimdor each answer to two ids, 1415 and 1463, 1414 and
1464. That is the duplication the Continent picker merges by name.

| id | name |
|---|---|
| 1411 | Durotar |
| 1412 | Mulgore |
| 1413 | The Barrens |
| 1414 | Kalimdor |
| 1415 | Eastern Kingdoms |
| 1416 | Alterac Mountains |
| 1417 | Arathi Highlands |
| 1418 | Badlands |
| 1419 | Blasted Lands |
| 1420 | Tirisfal Glades |
| 1421 | Silverpine Forest |
| 1422 | Western Plaguelands |
| 1423 | Eastern Plaguelands |
| 1424 | Hillsbrad Foothills |
| 1425 | The Hinterlands |
| 1426 | Dun Morogh |
| 1427 | Searing Gorge |
| 1428 | Burning Steppes |
| 1429 | Elwynn Forest |
| 1430 | Deadwind Pass |
| 1431 | Duskwood |
| 1432 | Loch Modan |
| 1433 | Redridge Mountains |
| 1434 | Stranglethorn Vale |
| 1435 | Swamp of Sorrows |
| 1436 | Westfall |
| 1437 | Wetlands |
| 1438 | Teldrassil |
| 1439 | Darkshore |
| 1440 | Ashenvale |
| 1441 | Thousand Needles |
| 1442 | Stonetalon Mountains |
| 1443 | Desolace |
| 1444 | Feralas |
| 1445 | Dustwallow Marsh |
| 1446 | Tanaris |
| 1447 | Azshara |
| 1448 | Felwood |
| 1449 | Un'Goro Crater |
| 1450 | Moonglade |
| 1451 | Silithus |
| 1452 | Winterspring |
| 1453 | Stormwind City |
| 1454 | Orgrimmar |
| 1455 | Ironforge |
| 1456 | Thunder Bluff |
| 1457 | Darnassus |
| 1458 | Undercity |
| 1463 | Eastern Kingdoms |
| 1464 | Kalimdor |
| 2482 | Mount Hyjal |
