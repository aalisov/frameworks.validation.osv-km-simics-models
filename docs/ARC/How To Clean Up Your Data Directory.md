# How To Clean Up Your Data Directory

![ARC Logo](https://sw-wiki.altera.com/twiki/pub/Software/ARC/arc-logo.jpg)


## About /p/psg/data/\<user\>/job Directories

Whenever you run a job in ARC a unique output directory for that job is automatically created in `/p/psg/data/<user>/job` for that job. This location automatically holds the stdout.txt and stderr.txt files that capture the output streams for you job. You can also read and write to this location as part of your job by referencing the `$ARC_JOB_STORAGE` environment variable from within whatever script or executable your job runs to do its work.

Over time you'll build up lots of files in this location. All of which count against your disk quota on `/p/psg/data/<user>`. So routinely cleaning it out is important.

You could, of course, just do an `rm -rf /p/psg/data/<user>/job/*` -- but that wouldn't be prudent. Na uh. You might delete directories for jobs that are currently queued or running. You might delete stuff you had meant to keep. I'm going to show you in this document a few different strategies for maintaining this space with a little finesse. A little more pizazz. And a lot safer.

## The Very Best Safest Way to keep your ARC Data Job Location Clean

This is the official way to keep your ARC data job location clean without affecting your running jobs. This method is highly recommended: <https://altera-corp.atlassian.net/wiki/spaces/tdmaInfra/pages/94740104/ARC+FAQ#HowtocleanupyourfinishedARCjobdatalocationscleanly>

## Compress To Save Space

If you want to keep stuff around a little longer but gain back some disk space on the NAS, you can ask ARC to compress all the files in these temporary storage directories. This command is safe. You can run it against all your jobs in the ARC database and only jobs that are in a terminal state will have their job storage location compressed. The `compress-job-storage` command only compresses files in the directory. It ignores sub-directories and their contents. For most users that's probably okay.

To compress the output for everything you've ever run:

- bash syntax:

> ```
> > for jobid in $(arc job-query user=ichesal)
> > do
> > arc job-compress-storage $jobid
> > done
> ```

- csh syntax:

> ```
> prompt> foreach jobid ( `arc job-query user=ichesal` )
> foreach? arc job-compress-storage $jobid
> foreach? end
> ```

If you just want to see what would have been done you can use the `--dry-run` option and the command won't actually change anything on disk. It'll just print what it would have compressed.

You can find out more about the `job-compress-storage` command by doing:

> ```
> > arc help job-compress-storage
> ```

  

## Delete Everything Except stderr/stdout.txt

If you're still hurting for space you can go one step further and delete files. The first type of delete wipes all the files in the job storage location except for stdout.txt, stderr.txt, jobenv.txt and any sub-directories that happen to exist in the job storage location.

Again, this command is safe and it'll only operate on jobs that are in terminal states. Do do a delete:

- bash syntax:

> ```
> > for jobid in `arc job-query user=ichesal`
> > do
> > arc job-delete-storage $jobid
> > done
> ```

- csh syntax:

> ```
> prompt> foreach jobid ( `arc job-query user=ichesal` )
> foreach? arc job-delete-storage $jobid
> foreach? end
> ```

If you just want to see what would have been done you can use the `--dry-run` option and the command won't actually change anything on disk. It'll just print what it would have deleted.

You can find out more about the `job-delete-storage` command by doing:

> ```
> > arc help job-delete-storage
> ```

## Delete by judging on last access time

The /data/$USER/job directory typically keep the log of your environment setup information and the std/sterr output of your tool runs. If you only need to keep the recent log files, here is the solution.

> ```
> /usr/bin/find /data/$USER/job -atime +180 -type f | /usr/bin/xargs rm -f
> ```

The find command above will find any files (-type f) that has not been access for 180 days (-atime +180), and run rm -f against them ( | xargs rm -f )

You can even make this a scheduled job by using UNIX command : crontab, so you will never have to do manual clean-up again.

> ```
> > crontab -e
> # add this line
> 1 0 * * * /usr/bin/find /data/$USER/job -atime +180 -type f | /usr/bin/xargs rm -f
> ```

The scheduled task above will run at 00:01AM everyday. Please refer to [Linux Crontab: 15 Awesome Cron Job Examples](http://www.thegeekstuff.com/2009/06/15-practical-crontab-examples/) for more crontab examples.

## Delete Everything

The last step you can take has the system delete the entire job storage directory for you. This gets rid of everything for a job. It even wipes away the job storage directory.

- bash syntax:

> ```
> > for jobid in `arc job-query user=ichesal`
> > do
> > arc job-delete-storage --all $jobid
> > done
> ```

- csh syntax:

> ```
> prompt> foreach jobid ( `arc job-query user=ichesal` )
> foreach? arc job-delete-storage --all $jobid
> foreach? end
> ```

## But MAN That Takes a Long Time!

As you run more and more jobs on the ARC farm cleaning up like this will take longer and longer because the cleanup routines will have to cycle through all your old job history. You can speed things up though by using the --limit option on `arc job-query` and limiting the query to only N jobs. By default `job-query` sorts the job IDs in descending order, high to low, so you get the most recent jobs first. To only clean up the last 1000 jobs you ran:

- bash syntax:

> ```
> > for jobid in `arc job-query --limit=1000 user=ichesal`
> > do
> > arc job-delete-storage --all $jobid
> > done
> ```

- csh syntax:

> ```
> prompt> foreach jobid ( `arc job-query --linit=1000 user=ichesal` )
> foreach? arc job-delete-storage --all $jobid
> foreach? end
> ```

And you can use the `--offset` option to keep cleaning up from where you left off. To clean the next 1000 newest jobs:

- bash syntax:

> ```
> > for jobid in `arc job-query --limit=1000 --offset=1000 user=ichesal`
> > do
> > arc job-delete-storage --all $jobid
> > done
> ```

- csh syntax:

> ```
> prompt> foreach jobid ( `arc job-query --linit=1000 --offset=1000 user=ichesal` )
> foreach? arc job-delete-storage --all $jobid
> foreach? end
> ```

And so on.
