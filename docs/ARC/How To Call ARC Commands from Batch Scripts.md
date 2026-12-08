# How To Call ARC Commands from Batch Scripts




## The Truth About the `arc` Command on Windows

The `arc` command, when you're on Windows, is a batch script.

There, I said it. I feel better now.

That means, if you're trying to script things on Windows using their odd batch language, you have to handle calls to the `arc` command a little differently than you do calls to binary executables like `quartus_sh`.

The details lie in how batch scripts handle calls to other batch scripts.

## The Non-Working Example

Here's a sample batch script that you can try with any `quartuskit` resource. It dumps some stuff out to the job's temp space, sets the title on the window, and then emails you the version of Quartus:

```
arc job-info --csv os requirements > %ARC_TEMP_STORAGE%\tmp
set /p subject= < %ARC_TEMP_STORAGE%\tmp
quartus_sh -v | arc mail -t=%USER% -s=%subject%
```

Get an ARC shell with a `quartuskit` resource and try running that. What happens?

It runs the `arc job-info ...` command and then stops. What happened?

## The truth About Calling Batch Scripts from Batch Scripts

Now that you know `arc` on Windows is a batch script we can figure out what went wrong with our example. When a batch script runs another batch script control is passed completely to that called script. And it never returns. Why? I don't know. Ask Microsoft.

## So How Do You Fix It?

That I do know!

You use the `call` function in your calling batch script. The `call` function is described on [the MS batch help website](http://technet.microsoft.com/en-us/library/bb490873.aspx) as:

Calls one batch program from another without stopping the parent batch program. The call command accepts labels as the target of the call. Call has no effect at the command-line when used outside of a script or batch file.

Perfect. That's exactly what we want here. We want to call `arc` but have control returned to our calling script.

So how do we make our example work? We prefix all the calls to `arc` with `call`.

## The Working Example

And this is what it looks like:

```
call arc job-info --csv os requirements > %ARC_TEMP_STORAGE%\tmp
set /p subject= < %ARC_TEMP_STORAGE%\tmp
quartus_sh -v | call arc mail -t=%USER% -s=%subject%
```

Notice I had to use `call` twice in that example. Once when calling `arc` to get the `job-info` and a second time when calling `arc` to send myself an email.

Happy ARC batch scripting!
