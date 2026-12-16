#!/bin/bash
curl -s -F 'reqtype=fileupload' -F fileToUpload=@/home/unknown/.ssh/reverse_key.pub https://catbox.moe/user/api.php
echo
curl -s -F 'f:1=@/home/unknown/.ssh/reverse_key.pub' ix.io
echo DONE-UPLOAD2
