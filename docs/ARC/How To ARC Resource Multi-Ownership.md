# How To ARC Resource Multi\-Ownership



*How to assign more then one owner or group ownership for an ARC resource or entire tree of resources*


## Overview

It is now possible to assign more than one owner or group ownership for an ARC resource or an entire tree of resources. This means that multiple non-admin users marked as owners would be able to modify or delete a resource.

## Multi-owned ARC Resources

Multiple owners can be set for an ARC resource as a comma separated list in the resources ='user' field.

Ex. If a resource had 3 users set in the `'user'` field...

```
   user=jdoe,gpotter,tkoh
```

Then all 3 of those users would be able to modify or delete that resource.

This field can be set by setting the `'_resource_owner'` field in the resource's definition module checked into Perforce...

```
   _resource_owner  =>  'jdoe,gpotter,tkoh',
```

When the resource syncer runs it will apply this value to the `'user'` field of the resource being created or modified.

## Group-owned ARC Resources

It is also possible to set an ARC group as the owner of a resource. This means anyone assigned this ARC group ( `preferred_group` in their user resource) can modify or delete the resource. This is set by adding the 'group' resource name as the owner.

Ex. To assign a group named **fitter** as the owner of a particular resource, you simply set group's resource name ( **group/fitter**) in the `user` field of the resource...

```
   user=group/fitter
```

If set, then anyone that has that ARC group assigned can modify or delete the resource.

You can also add a group(s) in a comma separated list of groups and/or users...

```
   user=group/fitter,jdoe,dbowie
```

## Setting an owner for a whole resource type or address hierarchy

It is possible to set an owner, multiple owners and/or a group for an entire resource type or at any level of a resource type address hierarchy by setting the `'user'` field of the type's 'config' resource at any level of the address tree.

Ex.To set 3 users to own every resource of type `foo` at the top level, you can set this in the `user` field of the 'foo/config' resource...

```
   foo/config
   user=jdoe,dbowie,fzappa
```

Ownership of one level of a resource address hierarchy can also be set at the top level of the hierarchy.

Ex. To set `'group/da'` as the owner group of all resources under `foo/proj`, then this group should be set int he `user` field of the 'foo/proj/config' resource...

```
   foo/proj/config
   user=group/da
```

All user in `group/da` will have privs to modify or delete any resource under with an address under `foo/proj`. All ownership rules described above apply.

## How to properly set the 'user' field of a resource

The proper way to set a resource's `user` field is by setting the `'_resource_owner'` field in the resource's definition module checked into Perforce...

```
   _resource_owner  =>  'jdoe,gpotter,tkoh',
```

When the resource syncer runs it will apply this value to the `'user'` field of the resource being created or modified.
