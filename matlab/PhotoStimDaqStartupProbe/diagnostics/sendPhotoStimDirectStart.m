function ok = sendPhotoStimDirectStart()
%SENDPHOTOSTIMDIRECTSTART Start the prepared test without using GOGO.
messageStruct = struct('messageData','PHOTOSTIM_DIRECT_START', ...
    'messageType','COM','confirmID',round(rand*1e6),'confirm',0);
bytes = hlp_serialize(messageStruct);
socket = java.net.DatagramSocket();
cleanup = onCleanup(@()socket.close());
address = java.net.InetAddress.getByName('127.0.0.1');
packet = java.net.DatagramPacket(bytes,numel(bytes),address,1813);
socket.send(packet);
ok = true;
end
