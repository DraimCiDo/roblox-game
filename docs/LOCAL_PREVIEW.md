# Local mechanics preview

The regular project and published gameplay are unchanged. The local adapter is off by default, carries no supported site layout, and refuses an unpublished preview unless a matching layout is supplied. This repository change does not add a place file, screenshots, item models or map geometry.

A site owner can configure a disposable private copy of the source. Keep all authored paths and coordinates out of version control. The local code-only Rojo project owns only the checked-in code under ReplicatedStorage, ServerScriptService and StarterPlayer; do not use it to synchronize an active, published or shared place.

Server-local settings:

- The scene layout supplies exact unique order terminal, delivery pad and original spawn paths, expected terminal and spawn centers, the ring's floor point and a point toward the hall. A live shape probe must also find a flat supported, clear delivery footprint.
- An optional spawn layout supplies exactly two guide centers, their unique parent path, common name and dimensions, the desired outward vector, the exact floor path and the floor height. A pre-existing character is not teleported or reloaded.
- Each optional storage or collections layout supplies the exact path and position of the approved marker or strip. Collections also requires the strip dimensions and a safe floor point.
- An optional small-display layout supplies six platform geometries, the expected glass geometries, six approach positions, a clear volume, an upright front vector and the relevant room and child names. The optional vehicle layout has an independent exact case, support and clear volume. Ordinary displays and the vehicle slot cannot share a platform.
- Admin is a separate, optional local flag. It accepts only existing allowlisted positive user IDs with an initialized local profile. No cloud saving, paid commerce or new remote names are added by the preview.

Keep both local flags off in the repository. Only the site owner should set them in a disposable local Studio source checkout if the place is unpublished, cloud data is disabled and the site owner has approved the exact layout. None of the sample tests uses map coordinates from a real place.
