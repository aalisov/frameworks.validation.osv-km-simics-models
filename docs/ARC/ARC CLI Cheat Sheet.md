# ARC CLI Cheat Sheet

**  
**

# **A**ltera **R**esource **C**omputing System

A table describing how to perform some common tasks on ARC. For more information on any of these commands see the command line help for each by specifying 'help' before the specific part of the command (i.e. 'arc help submit', arc help resource-info', etc...)

  

| Command/Steps | Description |  |
| --- | --- | --- |
| Help |  |  |
| `arc help` | High level command line help |  |
| `arc help [command]` | Detailed help for the specified command |  |
| Get information about jobs |  |  |
| `arc who` | List information on all active jobs |  |
| `arc job-query user=<username> status=queued` | List all of my queued job IDs |  |
| `arc job 123456` | Get all attributes of a particular job |  |
| `arc job 123456 user` | Get the user of a job |  |
| `arc job 123456 group` | Get the job's group |  |
| `arc job --csv 123456 id status priority command` | Get specified attributes of a job in comma separated value format |  |
| `arc job-query parent=123456` | List all jobs IDs that are immediate children of a particular parent job |  |
| Modify jobs |  |  |
| `arc job-cancel 123456` | Remove job from the queue, or kill it if it's running |  |
| `arc job-cancel --recursive 123456` | Remove/kill this job, and all of its children jobs |  |
| `arc job 123456 group=fitter priority=10` | Set the priority of a job to 10 and group to fitter |  |
| Working with sets of jobs |  |  |
| `arc job-query parent=123456 \| arc job --csv - id status iwd` | List job ID, status, and working directory in csv format for each of the child jobs |  |
| `arc job-query user=dchung status=queued \| arc job - priority=30` | Set the priority of all of my queued jobs to 30 |  |
| `arc job-query --limit=20 user=dchung parent=0 \| arc job --csv - id set_create_at iwd command` | List my last 20 top-level jobs along with some basic information about them |  |
| `` arc job-cancel `arc job-query user=mgort status=queued priority=31 os=linux64` `` | Cancel all my jobs queued at priority 31 on linux |  |
| `` arc job-query user=bxing status=queued \| arc job --csv - id iwd \| grep 'seed-1\\|seed-2' - \| grep 'exp1\\|exp2' - \| awk -F , '{print $1}' \| arc job - priority=67 ` `` | Reprioritize all Bill Xing's queued seed-1 and seed-2 jobs with string "exp1" or "exp2" in iwd field to 67 |  |
| Resources |  |  |
| `arc job` | Get details about your current shell, including the resources it's using |  |
| `arc shell mks,quartuskit/10.0/215/windows64` | Start a shell with the specified resources. Can also be used to add resources to an existing shell. |  |
| `arc resource modelsim_se-lic/dev` | Get the details about a specific resource |  |
| `arc resource-list acds/19.1` | List all resources of a particular type. In this case all acds 19,1 resources |  |
| `arc resource-list node/[os=windows64]` | List the Windows farm nodes that prefer jobs from the fitter group |  |
| `arc resource-info --all --csv node/[os=linux64] hostname` | List the hostnames all of the linux64 machines on the farm |  |
| Running jobs |  |  |
| `arc submit -t -- mkdir newdir` | Run a job of type 'test' on the farm that executes an arbitrary command in your current network directory |  |
| `arc submit os=linux64 priority=50 mem=16000 -- mkdir newdir` | Run an arbitrary command on the farm on Linux, with the specified priority that needs 16Gb of memory |  |
| `arc submit --watch quartuskit/10.0/219/linux64 os=linux64 -- quartus_sh -v` | Using the specific quartuskit 10.0 build 219 resource, run `quartus_sh -v` and display the progress of the job until it completes |  |
| `arc submit -I priority=90 mem=10000 -- gnome-terminal` | Run an interactive terminal with at least 10GB of memory. Useful for running gdb. Make sure to close the window after you're done! |  |
| `arc submit python/2.7.8 quartuskit/19.1 mem=10000 -- perl myscript.pl` | Run a job with the python 2.7.8 and latest quartuskit 19.1 build resource that needs 10GB of memory |  |
| `arc submit group=isolated priority=90 -- quartus_sh --flow compile sipo40` | Run a job on the isolated machines |  |
| Running jobs with scarce resources |  |  |
| `arc resource-claimed-count --ids modelsim_se-lic/dev` | List all jobs that claim this resource. Useful to see what jobs are tying up a license, etc. |  |
| `arc submit modelsim_se,modelsim_se-lic/dev -- msim` | Run `msim` on the farm. The job won't run until the scarce resource (the [ModelSim](https://sw-wiki.altera.com/twiki/bin/view/Software/ModelSim) license) is available. |  |
| `arc submit --local vcsmx,vcs-vcsmx-lic/vrtn-dev -- vcs` | Run `vcs` *locally.* If the scarce resource can't be acquired, it'll return immediately with a message and your job won't run. |  |
| Overlays |  |  |
| `> qshell quartuskit/10.0/219/windows64`  *(In the process, this will create a `quartuskit` overlay resource. You can run `arc job resources` to find out its exact name.)* | Setup a development environment shell, along with a build overlay. See [QShell Tutorial](https://altera-corp.atlassian.net/wiki/display/TTCNewHire/QShell+Tutorial) for general `qshell` usage. |  |
| `> arc link . p4`  *(This creates the overlay and returns its `id.` You can run `arc resource <id>` to get its details, including its `address.`)*  `> arc resource p4/<address> p4top=//acds/main`  *(This sets up your p4 overlay resource telling it to use the mainline. You can use this resource in any shell or job you like, e.g.: `arc shell p4/<address>` )* | Manually setup a Perforce resource overlay in the current directory, e.g. to sync out regtests outside of a qshell. |  |
| See wiki: <https://altera-corp.atlassian.net/wiki/spaces/tdmaInfra/pages/94748226/How+To+Create+ARC+Resource+Overlays> | Creating overlays manually, including for non-Quartus/ACDS resources |  |
| Recipes |  |  |
| *copy the qar file to a directory under /data, and from there:*  `> arc shell quartuskit/10.0/219`  `> quartus_sh --unqar mycircuit.qar`  `> arc submit os=linux priority=50 -- quartus_sh --flow compile mycircuit` | From Windows, submit a job that compiles a qar on Linux. *Note that the submitted farm job inherits the quartuskit resource in your shell.* |  |
| arc submit -- quartus\_sh --flow compile mycircuit | arc mail --to=dchung --subject="mycircuit is done!"= | On Linux, run a command using the resources in your current shell, and e-mail me once it's done |
| arc submit -- "quartus\_sh --flow compile mycircuit | call arc mail --to=dchung --subject=\\"mycircuit is done!\\""= | Same as above, but as a Windows job. |
| See wiki: <https://altera-corp.atlassian.net/wiki/spaces/tdmaInfra/pages/94747715/How+To+Call+ARC+Commands+from+Batch+Scripts> | Call ARC commands from batch scripts |  |
| User Preferences |  |  |
| `arc resource user/dchung preferred_group=fitter` | Set the default group your jobs run as |  |
| `arc resource user/dchung privileged_users=tborer,gquan` | Give others permission to modify your jobs |  |
| Using the ARC website, e.g. http://psg-sc-arc.sc.intel.com |  |  |
| After logging in, from the `Start` menu, select `Interactive Session` and follow the on screen steps | Start an interactive session  *For new users, please read How To Use Interactive Sessions Properly*  |  |
| From the `Jobs` menu, select `Go To Jobs...,` and enter the job ID of interest | View a particular job's details from the web page |  |
| After logging in, from the `Jobs` menu, select `My Jobs` | Browse your recent jobs |  |
| Click the `Resources` link at the top of the page. | Browse the available resources and view their properties |  |
| From the `Resources` menu, click `Compute Nodes` | See what machines are on the farm, and what they're currently running |  |
| After logging in, and navigating to a job, click  | Kill a job |  |
| After logging in, and navigating to a job, click  | Clone a job in a terminal state. Useful for rerunning a job that failed due to an issue that's since been corrected. |  |
| Using run-experiment on ARC |  |  |
| `arc shell bundle/experiments/10.1` | Setup an ARC shell with everything you need to run experiments. |  |
| Setup an `experiment.conf` and run `run-experiment` | Run an experiment |  |
| `parse-experiment` | Parse an experiment once the jobs are complete |  |
| `compare-qor-results` | Compare QoR differences between two sets of experiment results |  |
| `job-children-query` | Emulates the old `abc_query` command, displaying detailed information for the jobs submitted from under the current directory. A job ID argument can also be provided.  *(available ww31)* |  |
| `create-qor-experiment` | Setup an `experiment.conf` based on an existing QoR flow. This is the replacement for the old `setup_qor_experiment` utility. |  |
| `primary_tool quartuskit/10.0/219/windows64`  *(Notice the absence of the `-tar` part)* | Specifying a target build in your `experiment.conf` |  |
| `cluster_constraint arcgroup1=isolated,totalslots=1`  *(You'll also want to add a `machine_class` setting to target a single type of machine)* | `experiment.conf` settings to run isolated/runtime-sensitive experiments |  |
| Put the replacement files in a \[resource\_name\]/bin subdirectory. E.g. if you're using `quartuskit,` create a `quartuskit/bin` subdirectory and place your files there. `run-experiment` will auto-detect them and use them as replacements. | Setting up DLL replacements |  |
| Recreate the directory structure for your files, and use the `replace_tool_file` setting to specify each file replaced. E.g.  `replace_tool_file quartuskit/common/devinfo/ddb_cumulative_info.ddb`  `replace_tool_file quartuskit/common/devinfo/stratix/ddb_yeager_pad.ddb` | Replace arbitrary files |  |
| Use `primary_tool` to specify the name of your "overlay" resource. This can be identified in your qshell by running `arc job resources` and looking for the `quartuskit` or `acdskit` resource present. E.g.  `primary_tool quartuskit/data/dchung/219/acds/quartus/linux64` | How to run an experiment against a modified qshell "overlay" build. *Note that the qshell build must have been setup in a network location such as your s:/data directory. Also a word of warning that such overlay builds run directly off of the network disk, so jobs could run much slower than usual, especially on Windows!* |  |
| See wiki: <https://altera-corp.atlassian.net/wiki/spaces/tdmaInfra/pages/94747641/How+To+Compile+a+QAR> | Run a seed sweep against a qar-file, or just compile it once. *Note that you can also do this outside of the experiments framework by following some of the ARC recipes above.* |  |
