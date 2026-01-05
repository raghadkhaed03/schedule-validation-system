#Raghad Khaled 1200510
#Mohammad Arqoub 1211312


#!/bin/bash


# should be there one argument : file name 
if [ "$#" -ne 1 ]; then
    echo "Usage: $0 scheduleFile_name"
    exit 1
fi

file="$1"

# validate that the file exist and could read from 

if [ ! -f "$file" ]; then
    echo "Error: file '$file' not found"
    exit 1
fi

echo "Instructor Schedule file: $file "

totalTeachMin=0
totalOHMin=0

# array to store unique teaching days
teachingDays=()



# flag to detect time conflicts
conflictFound=0
#set the days has conflicts
conflictDays=()


#to check three cources or more 
threeConsecFound=0
threeConsecDays=()


#to check valid teaching days 
allowedDays=("S" "M" "W" "T" "Th")
invalidDayFound=0
invalidDays=()


# convert the time 
toMinutes() {
    local t="$1"

    # if the time have minutes 
    if [[ "$t" == *:* ]]; then
        local h=${t%:*}
        local m=${t#*:}

        # if time between  1-5 PM
        if (( h >= 1 && h <= 5 )); then
            h=$((h + 12))
        fi

        echo $(( h*60 + m ))
    else
        #time without minutes 
        local h=$t

        # if time between  1-5 PM
        if (( h >= 1 && h <= 5 )); then
            h=$((h + 12))
        fi

        echo $(( h*60 ))
    fi
}



# read and analyse each line 
while IFS= read -r line; do
    echo "__________________________"
    echo "LINE: $line"

    # Splite the Day : 
    day=$(echo "$line" | cut -d '|' -f1)
    echo "DAY: $day"
    
    #Validate Allowed Days
    isValidDay=0
    for d in "${allowedDays[@]}"; do
        if [[ "$day" == "$d" ]]; then
            isValidDay=1
            break
        fi
    done

    if (( isValidDay == 0 )); then
        echo ">>> INVALID DAY FOUND: $day"
        invalidDayFound=1
        
        if [[ ! " ${invalidDays[@]} " =~ " ${day} " ]]; then
            invalidDays+=("$day")
        fi
    fi


	# add day only if not already added (one time for the same day)
	if [[ ! " ${teachingDays[@]} " =~ " ${day} " ]]; then
   	 teachingDays+=("$day")
	fi


	# Reset arrays for this day (to check conflicts inside the same day)
    dayStartTimes=()
    dayEndTimes=()
    slotIndex=0
    
    
    # Splite the slots 
    slots=$(echo "$line" | cut -d '|' -f2)

    # Splite the slots by ;
    IFS=';' read -ra slotArray <<< "$slots"


 # show each slot
    for s in "${slotArray[@]}"; do
        echo "  SLOT: $s"

        # extract the time between [ ]
        timePart=$(echo "$s" | grep -o '\[[^]]*\]')

        # remove the brackets
        timePart=${timePart#"["}
        timePart=${timePart%"]"}

        # extract start time , end time 
        start=$(echo "$timePart" | cut -d '-' -f1)
        end=$(echo "$timePart" | cut -d '-' -f2)

        # extract subject name or OH
        subject=$(echo "$s" | sed 's/\[[^]]*\]//')
        subject=$(echo "$subject" | xargs)   # remove spaces

        echo "    START: $start"
        echo "    END:   $end"
        echo "    SUBJECT: $subject"

        # Convert times to minutes
        startMin=$(toMinutes "$start")
        endMin=$(toMinutes "$end")

        echo "    START-MIN: $startMin"
        echo "    END-MIN:   $endMin"
        
        # Calculate duration
	duration=$(( endMin - startMin ))
	echo "    DURATION: $duration minutes"


	 # TIME CONFLICT CHECK (inside the same day)
        # compare this slot with all previous slots of the same day
        for (( i=0; i<slotIndex; i++ )); do
            prevStart=${dayStartTimes[$i]}
            prevEnd=${dayEndTimes[$i]}

            # conflict if: newStart < prevEnd AND newEnd > prevStart
            if (( startMin < prevEnd && endMin > prevStart )); then
                echo ">>> TIME CONFLICT in day $day:"
                echo "    Current Slot: $startMin - $endMin"
                echo "    Previous Slot: $prevStart - $prevEnd"
                conflictFound=1
                 # add day only once to conflictDays
                if [[ ! " ${conflictDays[@]} " =~ " ${day} " ]]; then
                    conflictDays+=("$day")
                fi
            fi
        done

       # store for later conflict checks
        dayStartTimes[$slotIndex]=$startMin
        dayEndTimes[$slotIndex]=$endMin
        ((slotIndex++))
        

        # Distinguish between Course and Activity (OH) -subject type- 
        if [[ "$subject" == "OH" ]]; then
            activity="OH"
            course=""
        else
            course="$subject"
            activity=""
        fi

        echo "    COURSE-CODE: $course"
        echo "    ACTIVITY: $activity"
        
        
        # Add duration to appropriate counter
	if [[ "$activity" == "OH" ]]; then
  	  totalOHMin=$(( totalOHMin + duration ))
	else
	    totalTeachMin=$(( totalTeachMin + duration ))
	fi

    done
    
     # CHECK THREE CONSECUTIVE SLOTS
    if (( slotIndex >= 3 )); then
        for (( i=0; i<=slotIndex-3; i++ )); do
            s1=${dayStartTimes[$i]}
            e1=${dayEndTimes[$i]}

            s2=${dayStartTimes[$((i+1))]}
            e2=${dayEndTimes[$((i+1))]}

            s3=${dayStartTimes[$((i+2))]}
            e3=${dayEndTimes[$((i+2))]}
            
            # MUST BE THREE COURSES (not OH)
	subj1=$(echo "${slotArray[$i]}" | sed 's/\[[^]]*\]//') # extract the courceCode or OH without the time & spaces 
	subj1=$(echo "$subj1" | xargs) #remove spaces 

	subj2=$(echo "${slotArray[$((i+1))]}" | sed 's/\[[^]]*\]//')
	subj2=$(echo "$subj2" | xargs)

	subj3=$(echo "${slotArray[$((i+2))]}" | sed 's/\[[^]]*\]//') 
	subj3=$(echo "$subj3" | xargs)

	# Skip if any is OH
	if [[ "$subj1" == "OH" || "$subj2" == "OH" || "$subj3" == "OH" ]]; then
    	continue
	fi


            if (( e1 == s2 && e2 == s3 )); then
                echo ">>> THREE CONSECUTIVE CLASSES in day $day"
                threeConsecFound=1

                if [[ ! " ${threeConsecDays[@]} " =~ " ${day} " ]]; then
                    threeConsecDays+=("$day")
                fi
                break
            fi
        done
    fi
    

done < "$file"

echo "__________________________"
echo "TOTAL TEACHING MINUTES: $totalTeachMin"
echo "TOTAL OH MINUTES:       $totalOHMin"

teachHours=$(( totalTeachMin / 60 ))
ohHours=$(( totalOHMin / 60 ))

echo "TOTAL TEACHING HOURS: $teachHours"
echo "TOTAL OH HOURS:       $ohHours"
echo "__________________________"


# validate the teaching hours if between 12-18 per week
echo "< VALIDATING TEACHING LOAD (12–18 hours) >"
if (( teachHours >= 12 && teachHours <= 18 )); then
    echo "Teaching Load: VALID"
else
    echo "Teaching Load: INVALID (Teaching hours must be between 12 and 18)"
fi

# validate OH if at least 50% of teaching hours 
echo "< VALIDATING OH RATIO >"
requiredOH=$(( teachHours / 2 ))

if (( ohHours >= requiredOH )); then
    echo "OH Ratio: VALID"
else
    echo "OH Ratio: INVALID (OH must be at least 50% of teaching load)"
fi

#validate distribution across days 

echo "< VALIDATING DISTRIBUTION ACROSS DAYS >"

dayCount=${#teachingDays[@]}

echo "Number of teaching days: $dayCount"

if (( dayCount >= 4 )); then
    echo "Teaching Days Distribution: VALID"
else
    echo "Teaching Days Distribution: INVALID (Instructor must teach at least 4 days)"
fi


# validate time conflicts
echo "< VALIDATING TIME CONFLICTS >"
if (( conflictFound == 1 )); then
    echo -n "Time Conflicts: FOUND in days: "
    printf "%s " "${conflictDays[@]}"
    echo ""
else
    echo "Time Conflicts: NONE"
fi


#validate if there is three consecutive slots 
echo "< VALIDATING THREE CONSECUTIVE SLOTS >"

if (( threeConsecFound == 1 )); then
    echo -n "Three consecutive classes FOUND in days: "
    printf "%s " "${threeConsecDays[@]}"
    echo ""
else
    echo "Three consecutive classes: NONE"
fi



# validate allowed working days 
echo "< VALIDATING ALLOWED TEACHING DAYS >"
if (( invalidDayFound == 0 )); then
    echo "Allowed teaching days: VALID (all days correct)"
else
    echo -n "Allowed teaching days: INVALID (wrong days: "
    printf "%s " "${invalidDays[@]}"
    echo ")"
fi
