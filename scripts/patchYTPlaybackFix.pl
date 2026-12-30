#!/usr/bin/env perl
# Makes YTPlaybackFix's "Playback Client Spoof" switch work.
# v1.1 saves the switch as YTPlaybackFixSpoofEnabled but never reads it, so the
# spoof is always on. This puts its hooks in a group that only loads when the
# switch is on (or was never set). Changes apply the next time YouTube starts.
#
# Usage: patchYTPlaybackFix.pl <path to YouFixPlaybackIssues.xm>
# Safe to run twice. Fails if the source isn't laid out as expected.

use strict;
use warnings;

my $path = shift or die "Usage: $0 <path to YouFixPlaybackIssues.xm>\n";

open(my $in, '<:raw', $path) or die "Cannot read $path: $!\n";
my $source = do { local $/; <$in> };
close($in);

if ($source =~ /^%group Spoof\b/m && $source =~ /%init\(Spoof\)/) {
    print "YTPlaybackFix spoof switch already patched\n";
    exit 0;
}

die "$path already uses %group, %ctor or %init; check this patch against the new source\n"
    if $source =~ /^\s*%(?:group|ctor|init)\b/m;

# Wrap everything from the first %hook to the last %end
$source =~ s/^(%hook\b.*^%end)\b/%group Spoof\n\n$1\n\n%end/ms
    or die "No hooks found in $path\n";

$source =~ s/\s*\z/\n/;
$source .= <<'CTOR';

%ctor {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (![defaults objectForKey:@"YTPlaybackFixSpoofEnabled"] || [defaults boolForKey:@"YTPlaybackFixSpoofEnabled"]) {
        %init(Spoof);
    }
}
CTOR

open(my $out, '>:raw', $path) or die "Cannot write $path: $!\n";
print $out $source;
close($out) or die "Cannot write $path: $!\n";
print "Patched YTPlaybackFix spoof switch\n";
