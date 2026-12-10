# EP Diagram

## Create electrocardiographic ladder diagrams

The purpose of EP Diagram is to create ladder diagrams as they appear
in textbooks, but interactively on an iPad or Mac.  Ladder diagrams
are useful teaching tools for cardiologists, electrophysiologists, and trainees.  

## Version 5 ladder serialization

The JSON `.diagram` format stores each region under `ladder.regions` and each
mark only under `ladder.regions[].marks`. The in-memory UUID lookup registry is
rebuilt from those marks when decoding and is never written to the file.

Editor references use these ladder fields:

| Field | JSON representation | Default when absent |
| --- | --- | --- |
| `activeRegionID` | UUID string identifying a canonical region | No active region |
| `attachedMarkID` | UUID string identifying a canonical mark | No attached mark |
| `connectedMarkIDs` | Ordered array of canonical mark UUID strings | Empty array |

Writers omit absent optional IDs and always write `connectedMarkIDs`, including
an empty array. Readers also accept `null` for the two optional IDs. Unknown IDs
in these new reference fields, or duplicate canonical region/mark IDs, are errors.
Swift additionally rejects saving references to noncanonical object instances.
Other ladder fields retain their existing representations.

For versions 1–4 and earlier development version-5 files, Swift ignores the
serialized `registry` and reads only the IDs from embedded `activeRegion`,
`attachedMark`, and `connectedMarks` objects. Canonical records always win over
duplicate content; unresolved legacy references are discarded. A new reference
field takes precedence whenever present, even when explicitly null or empty.
Legacy references are used only when the corresponding new field is absent.

All document saves use `fileVersion: 5` and the new reference fields. Windows
writers should follow this representation rather than maintain duplicate records.
Earlier development version-5 readers may not accept this finalized schema.
Period colors retain their light/dark sRGB objects; compare RGBA components with
a tolerance of `0.00001` when testing cross-platform round trips.

## License

EP Diagram is open source, and licensed under the
[Apache License, Version 2.0](http://www.apache.org/licenses/LICENSE-2.0.html)

EP Diagram uses the Swift package
[BetterCodable](https://github.com/marksands/BetterCodable) whick is
licensed under the
[MIT License](https://github.com/marksands/BetterCodable/blob/master/LICENSE)
and is copyright 2019 by Mark Sands.  EP Diagram also uses the
[Dynamic](https://github.com/mhdhejazi/Dynamic#installation) package
of Mhd Hejaz.  No license or copyright information available.

Some public domain clipart used in the figures was obtained from
[clipartmax.com](https://www.clipartmax.com).  The
[mouse cursor icon](https://thenounproject.com/term/mouse-cursor/2280971/)
was created by iconpacks from the Noun Project and is licensed under a
Creative Commons license.  The ladder icon is from
[here](https://www.svgrepo.com/svg/160860/ladder) and is licensed
under the [CC0 license](https://www.svgrepo.com/page/licensing).

Some sample ECGs are licensed by
[CC BY 3](https://creativecommons.org/licenses/by/3.0/) and
[CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/).
Creators include
[Ceccomaster](https://commons.wikimedia.org/wiki/User:Ceccomaster),
and [litfl.com](https://litfl.com/karel-frederik-wenckebach/).

EP Studios is not liable for any errors that might occur from using
this app.

## Copyright

Copyright © 2019-2026
[EP Studios, Inc.](http://www.epstudiossoftware.com)

## Author

David Mann, MD

Email: [mannd@epstudiossoftware.com](mailto:mannd@epstudiossoftware.com)  
Website: [https://www.epstudiossoftware.com](https://www.epstudiossoftware.com)   
