# How To Create ARC Resource Overlays




## Overview

A resource overlay allows a software resource to be modified by a developer to include incremental changes. Such changes are localized within the resource-overlay directory and typically consist of a small subset of a software resource's total content. For example, a Quartus II daily build which is around 1GB can have e.g. a rebuilt quartus\_fitter executable overlayed with only the \< 1MB of space required for the executable itself; all other files in the daily build are accessed via symbolic link. This not only saves space and time during development, but it also ensures that what you run is identical to the daily build except for the intentionally rebuilt pieces.

This document explains how to create, use and clean up resource overlays on the [ARC](https://altera-corp.atlassian.net/wiki/spaces/tdmaInfra/pages/94735785/ARC+User+Information) farm using the `'arc resource-link'` command.

## Creating Resource Overlays

To create resource overlays in ARC you will use the `'arc resource-link'` command (See the 'The `arc resource-link` command' section below for a more detailed description of this command)

Each resource-overlay will require a directory to store its files; typically this will be located relative to your $HOTEL (/data/user) directory.

Example: To Create an overlay of the latest `quartus/9.1` resource

```
  $ arc resource-link -a $HOTEL/myQuartus quartus/9.1
  578
```

*Note: The **-a** to option recursively links to each file under the entire directory structure in the resource source directory.*

After this command is executed, you'll find a linked file set to the latest quartus/9.1 resource under $HOTEL/myQuartus. The number returned from this command (i.e. 578) is the resource id of the overlay resource created in ARC. The resource type in this case will be `quartus` and its address will reflect the overlay's location:

Ex.

```
   quartus/data/user/myQuartus
```

Now you may specify $HOTEL/myQuartus as a resource for jobs to run against. Since this is a linked copy of the Quartus 9.1 build, you may modify its contents in any way -- jobs submitted with this resource-overlay as a requirement will run with these modifications.

To modify a resource-overlay's contents, you will need to break the links inside the overlay directory and replace them with real files. Typically this is performed by the Makefile for a software resource; a script which creates a directory under a link-tree can be seen here. You can also perform this operation manually via the unlink shell command. Once the links are broken, you need to re-run the 'arc resource-link' command again to fill-in any surrounding links:

```
  $ arc resource-link -a $HOTEL/myQuartus
```

*Note that you no longer need to specify the original build's location (quartus/9.1 in this case), as this is tagged in the resource-overlay directory.*

## Using Resource Overlays

Once a resource-overlay is created, you may specify it as a requirement for submitted jobs. You can reference the overlay by using its resource name

```
  $ arc submit quartus/data/user/myQuartus -- quartus_cmd -v
```

or by it full path

```
  $ arc submit /data/user/myQuartus -- quartus_cmd -v
```

You will see this resource listed as any other ARC resource either through the ARC web interface or through the `'arc resource-list'` command (i.e. `arc resource-list quartus/data/user`).

Overlay resources can be used just like any other resource in the system and for any job type. For example, to use the resource in a sub-shell on the system you're currently logged-into:

```
  $ arc shell /data/user/myQuartus
```

Just like any other resource, you may intermix resource overlays with regular resources when specifying a job's requirements:

```
  $ arc shell /data/user/myQuartus nios2/9.1 modelsim
```

## Cleaning Up Resource Overlays

When you no longer need the resource overlay, follow these steps to clean up:

1\. Remove the resource from the ACE DB:

```
   % arc resource-delete resource_id 
```

Where resource\_id is the actual numeric resource id or the resource name and address (`quartus/data/user/myQuartus`).

2\. Remove the directory you pointed to for this overlay.

## The `'arc resource-link'` command

The following is taken from the ARC CLI help for this command ( `arc help resource-link` )

arc resource-link \[options\] \<resource-id-string\>

Create links within the specified which point to the given \<resource-id-string\> location. If the specified target directory does not exist, then it is created. For all directories and files in the given resource's location which do not exist in the target directory, a symbolic link is created.

Overlay directories may consist of regular files and symbolic links intermixed; this command will only create symbolic links for files and directories which do not exist, leaving any regular files untouched.

Once a resource overlay directory has been created and linked, an [ARC](https://sw-wiki.altera.com/twiki/bin/view/Software/ARC) overlay resource is created and can be used just like any other [ARC](https://sw-wiki.altera.com/twiki/bin/view/Software/ARC) resource in the system.

Also, once the overlay resource is created, it can be re-linked to the same resource by simply omitting the second parameter to the command (a reference to the original resource-id-string is stored in the overlay directory).

**Note**: For Windows (cmd shell) this command does not create symbolic links since this is not supported. Instead this command copies over the resource file set to the target directory and creates the corresponding [ARC](https://sw-wiki.altera.com/twiki/bin/view/Software/ARC) resource. Just like for Linux support, this command will only copy over files which do not exist in the target directory location.

The following options are supported:

```
   -f, --force - Force an unlink before linking. This destroys an existing
                 set of links for an existing overlay. Without this option
                 the command dies with an error if you try to overlay over
                 an existing overlay.

   -a, --all - Recursively links to each file under the entire directory
               structure in the resource source directory. If this option
               isn't passed in, then only upper level directories are
               linked to unless overlay files exist in the destination.

   -c, --copy - Copy the entire source location (resource) locally.
                (Note: This option really only applies for Linux. The copy 
                operation is default behavior on Windows based systems).

   -v. --verbose - Prints out status and progress messages to stdout

   -procs=[num] - Specify the number of processes ([num]) to use for linking 
                  and/or copying the resource locally. By default, this command 
                  uses uses the number of processes - 1 for deep linking and 
                  copying operations.
```

This command returns 0 if the resource links were created and/or the resource file set was copied successfully. Return 1 if not.
