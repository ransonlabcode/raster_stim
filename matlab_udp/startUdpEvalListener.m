function listener = startUdpEvalListener(localPort)
%STARTUDPEVALLISTENER Authenticated local MATLAB UDP evaluator.
% Commands are TOKEN <MATLAB code>, TOKEN NOWAIT <MATLAB code>, or
% TOKEN TAIL <number-of-lines>. NOWAIT executes without sending a reply.
% The token is written to C:\temp\mlkey.txt. Command-window output is
% captured in C:\temp\matlab_command_window.log while the listener runs.

if nargin ~= 1 || ~isscalar(localPort) || localPort < 1 || localPort > 65535
    error('localPort must be an integer in the range 1..65535.');
end
localPort = round(localPort);
keyDir = 'C:\temp';
if exist(keyDir,'dir') ~= 7, mkdir(keyDir); end
keyFile = fullfile(keyDir,'mlkey.txt');
keyFID = fopen(keyFile,'w');
if keyFID < 0, error('Could not write listener key file: %s',keyFile); end
cleanupKey = onCleanup(@()fclose(keyFID));
token = lower(char(java.util.UUID.randomUUID().toString()));
token = token(1:12);
fprintf(keyFID,'%s\n',token);
clear cleanupKey;

previousDiaryState = get(0,'Diary');
previousDiaryFile = get(0,'DiaryFile');
diaryFile = fullfile(keyDir,'matlab_command_window.log');
diary(diaryFile);

socket = java.net.DatagramSocket(localPort);
socket.setSoTimeout(1);
timerObj = timer('ExecutionMode','fixedSpacing','Period',0.01, ...
    'BusyMode','drop','TimerFcn',@pollSocket,'ErrorFcn',@timerError);
listener = struct('port',localPort,'token',token,'socket',socket, ...
    'timer',timerObj,'stop',@stopListener, ...
    'isRunning',@()strcmp(timerObj.Running,'on'), ...
    'keyFile',keyFile,'diaryFile',diaryFile);
fprintf(1,'UDP MATLAB evaluator listening on port %d\n',localPort);
fprintf(1,'Authorization token: %s\n',token);
fprintf(1,'Command format: TOKEN <MATLAB code> or TOKEN TAIL <lines>\n');
fprintf(1,'                 TOKEN NOWAIT <MATLAB code>\n');
start(timerObj);

fireTimers = {}; % retained for compatibility with listeners already holding this struct

    function pollSocket(~,~)
        for n = 1:32
            bytes = zeros(65535,1,'uint8');
            packet = java.net.DatagramPacket(bytes,numel(bytes));
            try
                socket.receive(packet);
            catch ME
                if isempty(strfind(char(ME.message),'timed out')) %#ok<STREMP>
                    warning('startUdpEvalListener:Receive',ME.message);
                end
                return;
            end
            received = typecast(packet.getData(),'uint8');
            received = received(1:packet.getLength());
            command = native2unicode(received(:)','UTF-8');
            reply = execute(command);
            if ~isempty(reply)
                sendReply(packet.getAddress(),packet.getPort(),reply);
            end
        end
    end

    function reply = execute(command)
        command = strtrim(command);
        separator = regexp(command,'\s+','once');
        if isempty(separator)
            reply = 'ERROR missing token and MATLAB code'; return;
        end
        if ~strcmp(command(1:separator-1),token)
            reply = 'ERROR unauthorized'; return;
        end
        code = strtrim(command(separator+1:end));
        nowait = regexp(code,'^NOWAIT\s+(.+)$','tokens','once','ignorecase');
        if ~isempty(nowait)
            scheduleNowaitEval(strtrim(nowait{1}));
            reply = '';
            return;
        end
        tailMatch = regexp(code,'^TAIL\s+(\d+)$','tokens','once','ignorecase');
        if ~isempty(tailMatch)
            nLines = min(5000,max(1,str2double(tailMatch{1})));
            reply = tailCommandWindow(nLines,diaryFile); return;
        end
        if isempty(code)
            reply = 'ERROR empty MATLAB code'; return;
        end
        try
            [captured,result] = evalc('evalin(''base'',code);'); %#ok<ASGLU>
            if isempty(strtrim(captured))
                reply = ['OK ' serialize(result)];
            else
                reply = ['OK ' captured];
            end
        catch ME
            reply = ['ERROR ' ME.getReport('basic','hyperlinks','off')];
        end
    end

    function scheduleNowaitEval(code)
        t = timer('ExecutionMode','singleShot','StartDelay',0.001, ...
            'TimerFcn',@runNowaitEval,'ErrorFcn',@nowaitTimerError);
        fireTimers{end+1}=t;
        start(t);
        function runNowaitEval(~,~)
            try
                evalin('base',code);
            catch ME
                warning('startUdpEvalListener:NowaitEval','%s', ...
                    ME.getReport('basic','hyperlinks','off'));
            end
            try
                stop(t); delete(t);
            catch
            end
        end
    end

    function nowaitTimerError(~,event)
        warning('startUdpEvalListener:NowaitTimer',event.Data.Message);
    end

    function sendReply(address,port,reply)
        bytes = unicode2native(reply,'UTF-8');
        socket.send(java.net.DatagramPacket(bytes,numel(bytes),address,port));
    end

    function stopListener()
        if ~isempty(timerObj) && isvalid(timerObj)
            stop(timerObj); delete(timerObj);
        end
        for k = 1:numel(fireTimers)
            try
                if isvalid(fireTimers{k}), stop(fireTimers{k}); delete(fireTimers{k}); end
            catch
            end
        end
        fireTimers = {}; % retained for compatibility with listeners already holding this struct
        if ~isempty(socket) && ~socket.isClosed(), socket.close(); end
        diary off;
        if strcmpi(previousDiaryState,'on') && ~isempty(previousDiaryFile)
            diary(previousDiaryFile);
        end
        fprintf(1,'UDP MATLAB evaluator stopped.\n');
    end

    function timerError(~,event)
        warning('startUdpEvalListener:Timer',event.Data.Message);
    end
end

function reply = tailCommandWindow(nLines,diaryFile)
try
    if exist(diaryFile,'file') ~= 2
        reply = 'OK <diary is empty>'; return;
    end
    lines = regexp(fileread(diaryFile),'\r\n|\n|\r','split');
    first = max(1,numel(lines)-nLines+1);
    excerpt = strjoin(lines(first:end),sprintf('\n'));
    maxReplyChars = 60000;
    if numel(excerpt) > maxReplyChars
        excerpt = ['[tail truncated to fit UDP reply]\n' excerpt(end-maxReplyChars+1:end)];
    end
    reply = ['OK ' excerpt];
catch ME
    reply = ['ERROR tail failed: ' ME.message];
end
end

function text = serialize(value)
try
    if ischar(value), text = value;
    elseif isnumeric(value) || islogical(value), text = mat2str(value);
    else, text = evalc('disp(value)');
    end
catch
    text = '<result could not be serialized>';
end
end

