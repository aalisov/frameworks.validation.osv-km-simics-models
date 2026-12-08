# ARC Command Line Interface

  

## Accessing The ARC CLI

In order to use the ARC CLI, or ARC in general, you must enable ARC for your environment by sourcing the appropriate setup script. This should be done in your \~/.bashrc.\<username\> file for bash users, \~/.cshrc.\<username\> file for cshrc users and you can create a CMD shortcut on windows and add it to properties for startup (see **'Setting up your user environment to use ARC'** below to have this all setup for you once so you do not need to do this manually).

  

| Shell | Source Script |
| --- | --- |
| CMD (Win) | p:\\psg\\ctools\\arc\\arc-env.bat |
| Bash | p:\\psg\\ctools\\arc\\arc.bashrc |
| Csh | p:\\psg\\ctools\\arc\\arc.cshrc |

### Setting up your user environment to use ARC 

The ARC environment setup file for you default shell should be sourced from your environment setup file (i.e. `~/bashrc.user, ~/.cshrc.username`). The following command helper script was added in PICE to facilitate adding this source block to your (or a user's) environment setup files so on Linux you should simply need to call this once: 

```
   /p/psg/ctools/arc/2019.1/bin/arc-add-source-env
```

**Only call this once. After you call it, start a new terminal to have your environment setup to use ARC. After that you do not need to do anything to have ARC as part of your environment.**

  

## The Single Command Line Entry Point: `arc`

There is only one command for the ARC system you need to remember: `arc`. Everything you do from the command line with ARC is done via this single command. And if you remember nothing else but this, remember: **you can always get help by saying** `arc help`.

The `help` action is the single point of entry for all the [ARC](https://sw-wiki.altera.com/twiki/bin/view/Software/ARC) CLI documentation. Without any additional arguments it'll tell you a little about your local ARC system and how to see help on more topics:

  

```
   % arc help
   
   ARC - the Altera Resource Computing System.

   arc is the Altera Resource Computing System's command line interface. Try:

      arc help simple         list most common commands
      arc help commands       list all commands
      arc help command        help on a specific command

      arc help states         list of states for jobs
      arc help environment    list environment variables
      arc help examples       some common examples

   There is a website for the ARC System that holds user-contributed information
   for the scripts used to access the system. You will find copious amounts of
   useful information here:        
```

```
      https://altera-corp.atlassian.net/wiki/display/tdmaInfra/ARC+User+Information

   ARC v2019.1, Built 2019.10.25@15:39:58
```

From here you can begin exploring the help documentation built in to the CLI.

## Common Command Line Syntax

There are six pieces to a command line call to `arc`. When supported, the syntax is always the same in every command and the order is strict.

`arc` `[1: command]` `[2: options]` `[3: resources]` `[4: key/value pairs]` `[5: --]` `[6: user arguments]`

  

1. `command` -- this is command you want to run. Things like `submit` or `help` or `job-info` are examples of `command` strings. You always need a command string. Without one [ARC](https://sw-wiki.altera.com/twiki/bin/view/Software/ARC) will print the general help message.
2. `options` -- Options are, obviously, optional controls you can use to change up how a command works. Options are always prefixed by either a `-` or a `--`. Options sometimes take values, and sometimes they don't. When an option does take a value, the value is supplied using an = sign as the separator.  See 'arc help \<command\>' for details on options and name=value pair options for each
3. `resources` -- Resources aren't available from all commands. But when they are available they have to show up after `options` and before `key/value pairs` on the command line. If you're specifying multiple resources you can separate them spaces or commas. For example:  
  
`foo,bar,moo/baz`  
  
Or:  
  
`foo bar moo/baz`  
  
Are equivalent resource requests that give you the same resources.
4. `key/value pairs` -- Not supported by all commands, but when they are available they come directly after resource requests. Key/value pairs are identified by the = sign separating two strings, where the first string is not prefixed with `-` or `--` (which would make it an option!). Your keys should be simple, character strings, with no spaces. Your values can be complex strings and you can include spaces if you quote the string appropriately for your shell.
5. `--` -- The `--` is optional, but useful. It tells the command line parser that all the command options, resources and kvp stuff is done and everything that follows `--` is user argument. In some cases you need this. For example, if your user argument looks like a kvp, you need `--` to indicate that it's not actually a kvp, but the user argument.
6. Everything else is treated as a user argument. What that means depends on the command. For specific details see `arc help <command>` .
